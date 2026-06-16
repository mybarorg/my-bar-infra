// Pont Cloud Deploy -> GitHub Release.
//
// Déclenché par une push subscription Pub/Sub sur le topic `clouddeploy-resources`
// (filtrée en amont : ResourceType=Rollout, DeliveryPipelineId=my-bar-frontend,
// TargetId=prod). À chaque rollout PROD qui atteint l'état SUCCEEDED, crée une
// GitHub Release taguée `prod-<sha7>` pointant sur le commit promu -> déclenche
// `release-apk.yml` (event `release: published`) qui builde et publie l'APK.
//
// Garanties :
//  - Idempotent : si la release du tag existe déjà, on ne fait rien (couvre les
//    notifications dupliquées de Pub/Sub et les re-runs).
//  - Autoritatif : on relit l'état du rollout via l'API Cloud Deploy plutôt que de
//    se fier au payload de la notification (le canary 10%->100% émet plusieurs
//    messages ; seul l'état terminal SUCCEEDED du Rollout nous intéresse).
//  - Auth GitHub via GitHub App (mybar-release-bot) : JWT App -> token
//    d'installation, signé avec la clé privée injectée depuis Secret Manager.

const functions = require('@google-cloud/functions-framework');
const crypto = require('node:crypto');
const { GoogleAuth } = require('google-auth-library');

const {
  PROD_TARGET = 'prod',
  GITHUB_OWNER,
  GITHUB_REPO,
  GITHUB_APP_ID,
  GITHUB_APP_INSTALLATION_ID,
  GITHUB_APP_PRIVATE_KEY, // PEM, injecté via secret_environment_variables (Secret Manager)
} = process.env;

const auth = new GoogleAuth({ scopes: 'https://www.googleapis.com/auth/cloud-platform' });
const CLOUD_DEPLOY = 'https://clouddeploy.googleapis.com/v1';

function base64url(input) {
  return Buffer.from(input).toString('base64url');
}

// JWT GitHub App (RS256) signé avec node:crypto — aucune dépendance JWT externe.
function buildAppJwt() {
  const now = Math.floor(Date.now() / 1000);
  const header = base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  // iat anti-dérive (-60s) ; exp <= 10 min imposé par GitHub.
  const payload = base64url(JSON.stringify({ iat: now - 60, exp: now + 540, iss: GITHUB_APP_ID }));
  const signingInput = `${header}.${payload}`;
  const signature = crypto.sign('RSA-SHA256', Buffer.from(signingInput), GITHUB_APP_PRIVATE_KEY);
  return `${signingInput}.${base64url(signature)}`;
}

async function installationToken() {
  const res = await fetch(
    `https://api.github.com/app/installations/${GITHUB_APP_INSTALLATION_ID}/access_tokens`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${buildAppJwt()}`,
        Accept: 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'User-Agent': 'mybar-release-bot',
      },
    },
  );
  if (!res.ok) throw new Error(`installation token failed: ${res.status} ${await res.text()}`);
  return (await res.json()).token;
}

async function cloudDeployGet(resourceName) {
  const client = await auth.getClient();
  const { data } = await client.request({ url: `${CLOUD_DEPLOY}/${resourceName}` });
  return data;
}

functions.http('handler', async (req, res) => {
  const message = req.body && req.body.message;
  if (!message || !message.attributes) {
    console.log('Ignore : enveloppe Pub/Sub absente.');
    return res.status(204).end();
  }

  const attrs = message.attributes;
  const rolloutName = attrs.Resource; // nom complet de la ressource (cf. clouddeploy-resources)

  try {
    // Garde-fou (le filtre de la subscription restreint déjà en amont).
    if (attrs.ResourceType !== 'Rollout' || !rolloutName) {
      console.log(`Ignore : ResourceType=${attrs.ResourceType}.`);
      return res.status(204).end();
    }

    // Lecture autoritative de l'état réel du rollout.
    const rollout = await cloudDeployGet(rolloutName);
    if (rollout.targetId !== PROD_TARGET) {
      console.log(`Ignore : targetId=${rollout.targetId}.`);
      return res.status(204).end();
    }
    if (rollout.state !== 'SUCCEEDED') {
      console.log(`Ignore : état du rollout=${rollout.state}.`);
      return res.status(204).end();
    }

    // Le commit promu est porté par une annotation de la release parente
    // (posée par deploy-dev.yml à la création de la release Cloud Deploy).
    const releaseName = rolloutName.split('/rollouts/')[0];
    const release = await cloudDeployGet(releaseName);
    const sha = release.annotations && release.annotations['commit-sha'];
    if (!sha) {
      // Sans SHA on ne peut pas taguer le bon commit ; un retry n'y changerait rien -> ack.
      console.error(`Annotation commit-sha absente sur ${releaseName} ; ack sans action.`);
      return res.status(204).end();
    }
    const shortSha = sha.substring(0, 7);
    const tag = `prod-${shortSha}`;

    const token = await installationToken();
    const ghHeaders = {
      Authorization: `Bearer ${token}`,
      Accept: 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      'User-Agent': 'mybar-release-bot',
      'Content-Type': 'application/json',
    };
    const repoBase = `https://api.github.com/repos/${GITHUB_OWNER}/${GITHUB_REPO}`;

    // Idempotence : la release du tag existe déjà -> rien à faire.
    const existing = await fetch(`${repoBase}/releases/tags/${tag}`, { headers: ghHeaders });
    if (existing.ok) {
      console.log(`Release ${tag} déjà présente ; skip.`);
      return res.status(204).end();
    }
    if (existing.status !== 404) {
      throw new Error(`lookup release par tag échoué : ${existing.status} ${await existing.text()}`);
    }

    const created = await fetch(`${repoBase}/releases`, {
      method: 'POST',
      headers: ghHeaders,
      body: JSON.stringify({
        tag_name: tag,
        target_commitish: sha, // crée le tag sur le commit exact promu en prod
        name: `Production ${tag}`,
        body: `Release automatique suite au rollout prod Cloud Deploy \`${rolloutName}\` (commit ${shortSha}).`,
        generate_release_notes: true,
      }),
    });
    if (!created.ok) {
      // 422 = tag/release créé entre-temps (course entre retries) -> idempotent.
      if (created.status === 422) {
        console.log(`Release ${tag} déjà créée (422) ; skip.`);
        return res.status(204).end();
      }
      throw new Error(`création de la release échouée : ${created.status} ${await created.text()}`);
    }

    console.log(`Release GitHub ${tag} créée @ ${sha}.`);
    return res.status(204).end();
  } catch (err) {
    // 5xx -> Pub/Sub réessaiera (back-off exponentiel). L'idempotence couvre les doublons.
    console.error(`Erreur du pont pour ${rolloutName || 'rollout inconnu'} :`, err);
    return res.status(500).end();
  }
});
