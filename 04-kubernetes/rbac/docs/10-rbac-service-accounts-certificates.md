# RBAC, Service Accounts, Certificates and kubeconfig

> **Status:** imported + expanded · **Source:** Google Docs — "K8 guide" (certificates, users/CSR, RBAC, Role/ClusterRole, ServiceAccounts, tokens, kubeconfig) + repo ajettesla/k8 (`security/certificate/*`, `security/clusterrole/*`, `security/serviceaccount/*`; private key `ajet.key` intentionally not copied) · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/rbac/config/sa.yaml`, `role.yaml`, `rolebinding.yaml`, `pod.yaml`, `clusterrole-pods-reader.yaml`, `csr-request.yaml`; `04-kubernetes/rbac/scripts/create-user-cert.sh`

## Goal

Understand who can do what in a cluster and why: how Kubernetes authenticates a
request (certificates, tokens, ServiceAccounts), how RBAC authorises it, how a
ServiceAccount gives a Pod an API identity and a token, and how kubeconfig ties
clusters, users and contexts together. By the end you can create a user safely,
grant least-privilege access, run a Pod with its own ServiceAccount, and debug
`Unauthorized` and `Forbidden` errors.

## Why this matters

Every request to the Kubernetes API goes through three questions:

1. **Authentication** — who are you? (client certificate, bearer token, OIDC,
   webhook, ServiceAccount token)
2. **Authorization** — are you allowed to do this? (RBAC, Node, Webhook, ABAC)
3. **Admission** — should this specific object be accepted/mutated/defaulted?
   (admission controllers/webhooks)

Defaults matter: applications run with the `default` ServiceAccount, and a
cluster-admin kubeconfig can do anything. If you skip RBAC design you either give
every workload `cluster-admin` (a compromised Pod owns the cluster) or nothing
(the Pod gets `403 Forbidden` and crashes). Certificates are the primary human
auth mechanism for self-managed clusters; lose the private key or leak it in Git
and anyone can impersonate that user until the certificate expires or the CA is
rotated.

**Why not share one admin kubeconfig with everyone?** There is no audit trail
tying actions to a person, revocation requires rotating the shared cert/CA, and a
mistake can delete production namespaces. Named users with scoped RoleBindings and
short-lived certificates are auditable and revocable. **Why not just use
hardcoded API tokens in apps?** ServiceAccounts give per-workload identity,
automatic audience-bound rotating tokens, and namespace-scoped RBAC.

## Prerequisites

- A running cluster where you can use `kubectl` with admin rights (see
  [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md))
- `openssl` and `base64` on your machine
- Basic familiarity with TLS certificates (public key, private key, CA)
- For the Pod lab: a cluster that can pull `bitnami/kubectl` (or swap in another
  image that contains `kubectl`/`curl`)

## Core concepts: What and How

### Certificates, briefly

Just as Linux has users, Kubernetes has users — and permissions for those users.
Kubernetes authenticates with **certificates** and authorises with **Role-Based
Access Control (RBAC)**. Before going further, it helps to be clear on what a
certificate is.

A certificate is essentially a **public key** plus some data about its owner — an
alias/identifier name, validity, and intended usage — with a **signature** over
that data made by the **certificate authority (CA)** private key. (The owner proves
possession of the matching private key during the TLS handshake.)

How that authenticates you:

- You present your certificate (it is public). The other side verifies that the
  certificate was signed by a CA it trusts and that you hold the matching private
  key (proof of possession in the TLS handshake).
- Certificates are normally signed by a **root certificate** that the system
  already trusts. Most computers ship with a set of trusted root public keys; this
  creates a **chain of trust**.
- If you made up your own root, it would not be recognised anywhere, because its
  public key is not pre-installed on other systems.

Kubernetes keeps its own root — the **cluster CA** (normally in
`/etc/kubernetes/pki/ca.crt` on kubeadm control-plane nodes, or mounted inside a
Minikube node). That is why an admin has to sign your certificate for the cluster
to trust you.

What the API server reads from a client certificate:

| Certificate field | Becomes |
|---|---|
| `CN` (Common Name) | the **username** |
| `O` (Organization) | a **group** (e.g. `system:masters`, `developers`) |
| `OU` (Organizational Unit) | additional group(s) |
| `signerName` / usage | what the cert may be used for (`client auth` here) |

An optional `O=developers` in the subject lets you bind RBAC to a **group** once
instead of every user.

### Authentication vs authorization vs admission

- **Authentication** answers *who*: client certificate, bearer token, OIDC ID
  token, static token file (lab only), webhook, or `system:serviceaccount:<ns>:<name>`
  for Pods. Keycloak/LDAP/cloud IAM are usually wired as OIDC or an authenticating
  webhook.
- **Authorization** answers *what*: RBAC is the standard authorizer. It evaluates
  the authenticated user/groups (or ServiceAccount) against Role/ClusterRole rules
  bound by RoleBinding/ClusterRoleBinding. Other authorizers (Node for kubelets,
  Webhook for OPA/Kyverno-style policy) may be stacked; RBAC is allow-only — there
  are no "deny" rules, only absence of an allow.
- **Admission** answers *should this exact request be allowed*: validating and
  mutating admission webhooks, Pod Security Admission, ResourceQuota, etc. It runs
  after RBAC and only for writes.

When a request fails, the status code tells you the stage:

| Response | Stage | Meaning |
|---|---|---|
| `401 Unauthorized` | authentication | cert/token missing, expired, signed by an untrusted CA, or wrong cluster |
| `403 Forbidden` | authorization | authenticated, but no RBAC rule allows this verb/resource (or admission denied by policy — check the message) |

### Users, groups and ServiceAccounts

- **Users** are not Kubernetes objects. There is no `User` resource you can create
  or list. A user exists only as a credential identity (certificate subject, token,
  OIDC claim, exec plugin). You cannot delete a user from etcd; you revoke them by
  rotating their credentials or removing bindings.
- **Groups** are also not objects. Group names come from the identity provider:
  `system:authenticated`, `system:unauthenticated`, `system:masters` (cluster-admin),
  `system:serviceaccounts` (all SAs), `system:serviceaccounts:<ns>`, plus any `O=`
  values in a certificate or OIDC claim.
- **ServiceAccounts** *are* namespaced API objects for workloads (non-human
  identity). Each Pod runs as exactly one ServiceAccount (default one if omitted).
  Users are cluster-scoped identities; ServiceAccounts are namespaced and their
  usernames are `system:serviceaccount:<namespace>:<name>`.

**Why can't I see users with `kubectl get users`?** Because Kubernetes only
authenticates tokens/certificates — it does not store user accounts. That is why
RBAC subjects refer to names (`kind: User`, `name: ajet`) rather than object UIDs.

### RBAC objects

Two objects matter:

- **ClusterRole** (or namespace-scoped Role) — names the verbs (`get`, `list`,
  `watch`, `delete`, …) allowed on which resources.
- **ClusterRoleBinding** (or RoleBinding) — associates that role with the user. This
  is the bridge between authentication and authorisation.

#### Role vs ClusterRole

| Feature | Role | ClusterRole |
|---|---|---|
| Scope | Namespace-specific | Cluster-wide (or namespace-scoped if bound with a RoleBinding) |
| Target resources | Resources within a single namespace | Resources across the entire cluster or specific namespaces |
| Binding | RoleBinding | ClusterRoleBinding (or RoleBinding for a namespace-scoped grant) |
| Use case | Namespace access control | Cluster-wide access control or reusable namespace-agnostic roles |

#### What binds to what

| Resource | Binding type | Scope |
|---|---|---|
| Role | RoleBinding | Limited to a specific namespace |
| ClusterRole | ClusterRoleBinding | Cluster-wide |
| ClusterRole | RoleBinding | Limited to a specific namespace (reuse rules, grant only in that namespace) |

ClusterRoles can also cover **cluster-scoped resources** (nodes, namespaces,
persistentvolumes, clusterroles) and non-resource URLs (`/healthz`, `/metrics`).
A Role can never grant cluster-scoped resources; you need a ClusterRole, and
usually a ClusterRoleBinding, for those.

#### Anatomy of a rule

```yaml
rules:
  - apiGroups: [""]              # "" is the core API group (pods, services, secrets)
    resources: ["pods", "pods/log"]
    verbs: ["get", "list", "watch"]
    resourceNames: []            # optional: restrict to specific object names
  - apiGroups: ["apps"]
    resources: ["deployments"]
    verbs: ["get", "list", "update", "patch"]
```

- `apiGroups`: `""` (core), `apps`, `batch`, `networking.k8s.io`,
  `rbac.authorization.k8s.io`, `certificates.k8s.io`, …
- `resources`: plural resource names, plus subresources like `pods/log`,
  `pods/exec` (allowing `create` on `pods/exec` == shell into Pods) and
  `deployments/scale`.
- `verbs`: `get`, `list`, `watch`, `create`, `update`, `patch`, `delete`,
  `deletecollection`; also `use` for PodSecurityPolicies/PSA-ish edge cases,
  `impersonate`, `bind`, `escalate`.
- `resourceNames` cannot restrict `list`/`watch`/`create` because the name is not
  known at list time (for `create`, the name is in the body). Only restrict
  `get`/`update`/`patch`/`delete`.
- Wildcards (`*`) exist but hurt least privilege and audits; avoid for app roles.

**Why bind a ClusterRole with a RoleBinding?** It lets you define reusable
permissions once (e.g. "can read pods") and grant them only inside a namespace.
A ClusterRoleBinding would grant them in every namespace.

**Why do I see `system:` roles and bindings?** Kubernetes bootstraps built-in
roles (`cluster-admin`, `admin`, `edit`, `view`) and controllers bind them to
control-plane identities. Do not edit built-in roles unless you understand the
consequences; create your own roles.

**Aggregated ClusterRoles** let you combine rules from several ClusterRoles via
`aggregationRule.clusterRoleSelectors` (used by `admin`/`edit`/`view` to pick up
custom resources). Mostly relevant for CRD authors.

#### Escalation and privilege

You cannot create/update a Role or Binding to grant permissions you do not
already hold unless you have `escalate`/`bind` on the role or are cluster-admin
(RBAC prevents privilege escalation). `system:masters` (usually the admin
kubeconfig) bypasses RBAC entirely — treat it as root.

### Service accounts

A ServiceAccount is an account designed for use by applications running in a Pod to
communicate with the Kubernetes API server. Unlike normal user accounts, which are
for human interaction, service accounts are non-interactive accounts managed by
Kubernetes.

What is a ServiceAccount?

- It provides an identity for processes running in Pods to interact with the
  Kubernetes API.
- Each Pod can be associated with one service account.
- By default, a service account is automatically assigned to a Pod if none is
  specified.

Key features:

- **Authentication** — provides a token (JWT) for Pod-to-API communication.
- **Authorization** — can be associated with Roles and RoleBindings for fine-grained
  access control.
- **Namespace isolation** — service accounts are namespace-specific.
- **Default ServiceAccount** — every namespace has a `default` ServiceAccount created
  automatically.

Default behaviour: when a Pod is created without specifying a service account it uses
the namespace's `default` ServiceAccount, and the service account token is projected
into the Pod so it can reach the API.

**How does the token get into the Pod?** The kubelet's token manager requests a
short-lived, audience-bound JWT from the API server (`TokenRequest` API) and
projects it into the Pod through a projected volume alongside `ca.crt` and
`namespace`. The kubelet refreshes the token before expiry (typically ~1 hour TTL,
rotated when 80% elapsed); the file path stays the same, so clients must re-read
the file rather than cache it forever. `automountServiceAccountToken: false` (on
the Pod or ServiceAccount) disables this mount for Pods that never call the API.

### Service account tokens

A ServiceAccount token is a **JWT (JSON Web Token)** used by Pods to authenticate to
the Kubernetes API server. Every service account has (or can request) a token so that
applications running in a Pod can authenticate and interact with the API securely.

#### How the tokens work

- **ServiceAccount creation** — historically, creating a service account caused
  Kubernetes to generate a long-lived token Secret. Since Kubernetes 1.24 that no
  longer happens automatically; Pods get short-lived projected tokens, and you can
  mint explicit time-limited tokens with `kubectl create token`.
- **Mounting into Pods** — the token (with CA data) is automatically mounted into the
  Pod using that service account, by default at
  `/var/run/secrets/kubernetes.io/serviceaccount/token`. The Pod uses it to
  authenticate to the API server.
- **Roles and permissions** — the service account is associated with permissions via
  RBAC. Those roles define what the Pod may do (read Pods, write Services, …).
- **JWT format** — a JWT has three parts:
  - **Header** — metadata about the token (type, signing algorithm).
  - **Payload** — the claims: the service account's name and namespace, audience,
    expiry, and its identity, e.g. `system:serviceaccount:<namespace>:<name>`.
  - **Signature** — verifies integrity and authenticity; signed by the API server's
    service-account signing key.
- **Expiry** — projected/bound tokens have a lifetime and are rotated by the
  kubelet. Legacy long-lived Secret tokens do not expire by default. Long-lived
  tokens are a security risk if not handled carefully.
- **Authentication** — when a Pod calls the API server it sends the token in the
  `Authorization: Bearer <service-account-token>` header:

  ```text
  Authorization: Bearer <service-account-token>
  ```

  The API server validates the token signature, audience and expiry, looks up the
  ServiceAccount (and its referenced token Secret if legacy), checks permissions
  via RBAC, and allows or denies the request. Deleting the ServiceAccount
  invalidates its tokens; deleting a legacy token Secret invalidates that token.

#### What is mounted into the Pod

| File | Contents |
|---|---|
| `/var/run/secrets/kubernetes.io/serviceaccount/token` | The token (JWT) containing the credentials |
| `/var/run/secrets/kubernetes.io/serviceaccount/ca.crt` | CA certificate used to verify the API server's certificate |
| `/var/run/secrets/kubernetes.io/serviceaccount/namespace` | The namespace the Pod is running in |

The API server's address is not a file — the kubelet passes it to the container as
the environment variables `KUBERNETES_SERVICE_HOST` and `KUBERNETES_SERVICE_PORT`.

```bash
kubectl exec -it pod/kubectl-pod -- ls /var/run/secrets/kubernetes.io/serviceaccount/
kubectl exec -it pod/kubectl-pod -- env | grep KUBERNETES_SERVICE
```

#### The flow, step by step

1. **Pod initialisation**
   - A Pod is created. Kubernetes assigns it a service account (`default` if none is
     specified).
   - The kubelet's token manager requests a bound JWT for that service account and
     projects it (plus `ca.crt` and `namespace`) into the Pod.
2. **The Pod calls the Kubernetes API**
   - To list Pods in its namespace, it sends a request with the mounted token in the
     `Authorization: Bearer <service-account-token>` header.
3. **The API server verifies the token**
   - It checks the signature, issuer and audience, and expiry to confirm the token is
     authentic.
   - It checks whether the service account has the RBAC permissions for the requested
     action.
   - If valid, it processes the request and responds; if permissions are insufficient
     it returns `403 Forbidden`.
4. **RBAC decides what is allowed**
   - Service account tokens are bound by RBAC policies. For example, this Role allows
     reading Pods:

   ```yaml
   kind: Role
   apiVersion: rbac.authorization.k8s.io/v1
   metadata:
     namespace: default
     name: pod-reader
   rules:
   - apiGroups: [""]
     resources: ["pods"]
     verbs: ["get", "list"]
   ```

   and this RoleBinding grants it to the `default` service account:

   ```yaml
   kind: RoleBinding
   apiVersion: rbac.authorization.k8s.io/v1
   metadata:
     name: read-pods
     namespace: default
   subjects:
   - kind: ServiceAccount
     name: default
     namespace: default
   roleRef:
     kind: Role
     name: pod-reader
     apiGroup: rbac.authorization.k8s.io
   ```

   That binding is what allows the `default` service account in the `default`
   namespace to `get` and `list` Pods in the same namespace.

#### Using a token manually

To interact with Kubernetes by hand using a service account token:

```bash
# 1. Mint a short-lived token (Kubernetes 1.24+)
kubectl create token pod-access-sa --duration=1h

# 2. Call the API server with it
curl -k -H "Authorization: Bearer <your-token>" https://<k8s-api-server>/api/v1/pods
```

You can also read the token currently projected into a Pod:

```bash
kubectl exec pod/kubectl-pod -- cat /var/run/secrets/kubernetes.io/serviceaccount/token
```

Replace `<your-token>` with the token and `<k8s-api-server>` with the API server
address (or put it in a kubeconfig as a user token).

> **Note:** since Kubernetes 1.24 ServiceAccounts no longer get a long-lived token
> Secret automatically. Either create one explicitly (`kubectl create token
> <service-account-name>`), or request a time-limited token, which is also what the
> Pod mount uses by default. The legacy Secret-based flow (shown in many older
> tutorials) creates a token that never expires — avoid it unless a tool absolutely
> requires a static token.

#### Token expiry and rotation

- **Expiration** — in Kubernetes 1.24 and later, service account tokens can have a
  limited lifetime. This is configured with the API server flags
  `--service-account-issuer` and `--service-account-signing-key-file`; projected
  token TTLs are set on the Pod's projected volume (`expirationSeconds`, minimum
  600 s, default 3600 s).
- **Rotation** — tokens are rotated periodically by the kubelet when configured to
  do so. Long-lived tokens (legacy Secret default) do not expire automatically.
- `kubectl create token` signs a JWT bound to the ServiceAccount with a chosen
  lifetime (default 1 h) and audience; it is not stored in etcd, so it cannot be
  listed or individually revoked — it expires or becomes invalid when the SA is
  deleted.

#### `imagePullSecrets` and other uses

A ServiceAccount can carry `imagePullSecrets` (registry credentials) and custom
metadata. Pods using that ServiceAccount automatically inherit those pull secrets
without repeating them in every Pod spec:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: builder
imagePullSecrets:
  - name: registry-credentials
```

The `default` ServiceAccount also automatically has pull secrets injected by a
controller when new Secrets of type `kubernetes.io/dockerconfigjson` are created in
the namespace (legacy behavior still present for the `default` SA). Prefer
explicitly attaching pull secrets to dedicated ServiceAccounts and setting
`automountServiceAccountToken: false` when the Pod does not need API access. See
[Configuration: ConfigMaps and Secrets](../../configuration/docs/04-configmaps-and-secrets.md) for creating
docker-registry Secrets.

#### Least-privilege defaults for workloads

- Use a dedicated ServiceAccount per workload/app; do not share `default`.
- Set `automountServiceAccountToken: false` on Pods/ServiceAccounts that never call
  the API (most web apps).
- Do not bind `cluster-admin` to application ServiceAccounts; grant only the
  namespaced verbs/resources needed.
- If a Pod needs API access, give it a RoleBinding in its own namespace (not
  ClusterRoleBinding) unless it genuinely manages cluster-scoped resources.
- Limit who can `create` Pods with arbitrary `serviceAccountName`: any user who can
  create a Pod can effectively use any ServiceAccount in that namespace (and
  `pods/exec`, `secrets` read are privilege transitions). Treat those verbs as
  sensitive.
- Rotate/remove legacy token Secrets. Prefer short-lived `kubectl create token` for
  automation outside the cluster.

### kubeconfig: clusters, users and contexts

We authenticate with the API server on every `kubectl` call. Doing it with flags gets
old quickly:

```bash
kubectl get pods \
  --server https://my-kube-playground:6443 \
  --client-key admin.key \
  --client-certificate admin.crt \
  --certificate-authority ca.crt
```

So instead we store the same details in a **kubeconfig** file and point kubectl at it:

```bash
kubectl get pods --kubeconfig config
```

The default path is `$HOME/.kube/config` (or `$KUBECONFIG`, which can be a
colon-separated list of files merged in order). A kubeconfig has three sections —
`clusters`, `contexts`, `users` — plus `current-context`.

#### Clusters

Defines the clusters: where their API server is, and the CA data used to verify it.
Each entry tells kubectl where and how to connect to one cluster.

Key fields:

- **Name** — a unique identifier for the cluster.
- **Server** — URL of the API server, e.g. `https://<API_SERVER_IP>:6443`.
- **Certificate authority** — the CA certificate used to verify the API server's TLS
  certificate (`certificate-authority` file path or
  `certificate-authority-data` base64). `insecure-skip-tls-verify: true` disables
  verification and should never be used outside a throwaway lab.

```yaml
clusters:
- name: my-cluster
  cluster:
    server: https://192.168.0.1:6443
    certificate-authority: /path/to/ca.crt
```

#### Users

Defines the credentials and authentication methods used to access a cluster.

Key fields:

- **Name** — a unique identifier for the user.
- **User** — the auth info, which can be:
  - **Client certificate and key** — certificate-based authentication
  - **Token** — bearer token (ServiceAccount token or OIDC/static token)
  - **Username and password** — basic auth (rare, deprecated, not recommended)
  - **Exec plugin** — fetches credentials dynamically (e.g. AWS IAM authenticator,
    GCP, Azure, OIDC helper)
  - **Auth provider** — legacy cloud provider integration (largely replaced by exec
    plugins)

```yaml
users:
- name: dev-user
  user:
    client-certificate: /path/to/client.crt
    client-key: /path/to/client.key
- name: token-user
  user:
    token: my-access-token
```

`client-certificate`/`client-key` are used for mutual TLS; `token` is an alternative
using a bearer token. Paths are relative to the kubeconfig file's directory unless
absolute; the `-data` variants embed base64 content instead.

#### Contexts

A context is the combination of a **cluster**, a **user** and a **namespace**. It is
what lets you switch between environments quickly.

Key fields:

- **Name** — a unique identifier for the context.
- **Cluster** — refers to an entry in `clusters`.
- **User** — refers to an entry in `users`.
- **Namespace** — default namespace for commands (optional).

```yaml
contexts:
- name: dev-context
  context:
    cluster: my-cluster
    user: dev-user
    namespace: dev
```

#### Putting it together

The kubeconfig ties the three sections together through contexts — a context ties a
user to a cluster (and optionally a namespace).

```yaml
apiVersion: v1
kind: Config
clusters:
- name: my-cluster
  cluster:
    server: https://192.168.0.1:6443
    certificate-authority: /path/to/ca.crt
contexts:
- name: dev-context
  context:
    cluster: my-cluster
    user: dev-user
    namespace: dev
users:
- name: dev-user
  user:
    client-certificate: /path/to/client.crt
    client-key: /path/to/client.key
current-context: dev-context
```

Common commands:

```bash
kubectl config view
kubectl config get-contexts
kubectl config current-context
kubectl config use-context <context-name>
kubectl config set-context --current --namespace=dev
```

Add a user's credentials to an existing kubeconfig without hand-editing YAML:

```bash
kubectl config set-credentials ajet \
  --client-certificate=$PWD/ajet/ajet.crt \
  --client-key=$PWD/ajet/ajet.key
kubectl config set-context ajet@minikube --cluster=minikube --user=ajet
kubectl config use-context ajet@minikube
```

(Cluster name differs per setup; check `kubectl config get-clusters`.)

## Steps

### 1. Create a user with a CSR (safe workflow)

The flow: generate a private key → generate a certificate signing request (CSR) →
send the CSR to Kubernetes as a `CertificateSigningRequest` object → the cluster
admin approves it → the API server signs it with the cluster CA → you get a
certificate that the cluster trusts.

The selector script also automates key+CSR creation:

```bash
chmod +x 04-kubernetes/rbac/scripts/create-user-cert.sh
./04-kubernetes/rbac/scripts/create-user-cert.sh ajet /tmp/k8-user
# Creates /tmp/k8-user/ajet/ajet.key and ajet.csr (CN=ajet, O=developers)
```

Or run the commands manually:

```bash
# The user's private key
openssl genrsa -out ajet.key 2048

# A CSR whose Common Name (CN) is the user's name; O becomes a group
openssl req -new -key ajet.key -out ajet.csr -subj "/CN=ajet/O=developers"

# Base64 single-line encode the CSR for the manifest
cat ajet.csr | base64 | tr -d '\n'
```

> **Security:** keep the private key off Git and shared machines. The original
> `ajettesla/k8` repo committed `security/certificate/ajet.key`; that key must be
> considered compromised — do not reuse or copy it. Generate a fresh key locally.

Submit the CSR using the template `04-kubernetes/rbac/config/csr-request.yaml`, which
matches the manifest below. Replace `<BASE64_ENCODED_CSR>` with the output of the
`base64` command:

```yaml
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: ajet
spec:
  request: <BASE64_ENCODED_CSR>      # output of the base64 command above
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400           # one day
  usages:
  - client auth
```

The important field here is `usages`: it defines the purpose of the certificate. A
client certificate uses `client auth`; a CA or intermediate certificate would use
signing usages, which lets it sign and issue certificates for other users. Always
specify the correct usage when creating a certificate. `signerName` picks which
controller signs the CSR: `kubernetes.io/kube-apiserver-client` for user certs,
`kubernetes.io/kubelet-serving`/`kubernetes.io/kube-apiserver-client-kubelet` for
nodes. Unknown signers stay Pending unless a custom signer handles them; built-in
signers have their own auto-approval policies (e.g. kubelet CSRs are auto-approved
in many setups, user client CSRs are **not** — an admin must approve).

```bash
# Submit the CSR (after substituting the base64 value)
kubectl apply -f /tmp/k8-user/ajet.csr-request.yaml
# Or from the template with envsubst/sed:
sed "s|<BASE64_CSR>|$(base64 -w0 /tmp/k8-user/ajet/ajet.csr)|" \
  04-kubernetes/rbac/config/csr-request.yaml | kubectl apply -f -
```

Now approve or deny the request, and watch it:

```bash
# List pending requests
kubectl get csr

# Approve — the API server signs it
kubectl certificate approve ajet

# Or deny
kubectl certificate deny ajet

# The signed certificate is now in .status.certificate
kubectl get csr ajet -o jsonpath='{.status.certificate}' | base64 --decode > ajet.crt
```

You now hold `ajet.key` and `ajet.crt`. Authentication is done; the next question is
what the user is allowed to do. Confirm the certificate subject and that it is
signed by the cluster CA:

```bash
openssl x509 -in ajet.crt -noout -subject -issuer -dates
kubectl delete csr ajet
```

CSR objects can be deleted after you download the certificate; the certificate
remains valid until it expires.

### 2. Authorise with RBAC

The manifest equivalent of the imperative commands is
`04-kubernetes/rbac/config/clusterrole-pods-reader.yaml`:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: pods-reader
rules:
  - apiGroups: [""]
    resources: ["pods"]
    verbs: ["get", "list", "watch"]
```

```bash
# Apply the ClusterRole and bind it to the user ajet
kubectl apply -f 04-kubernetes/rbac/config/clusterrole-pods-reader.yaml
kubectl create clusterrolebinding pods-readaccess \
  --clusterrole=pods-reader --user=ajet

# Imperative equivalents
kubectl create clusterrole test --verb=get,list,watch --resource=pods
kubectl create clusterrolebinding pods-readaccess --clusterrole=test --user=ajet
```

Test it by acting as that user:

```bash
kubectl get pods --as=ajet
kubectl auth can-i list pods --as=ajet
kubectl auth can-i delete pods --as=ajet
```

Expected: `list` is `yes`, `delete` is `no`; `get pods --as=ajet` works because
`--as` makes the API server impersonate the user (admin credentials need the
`impersonate` verb, which `system:masters` has). To test the real certificate instead,
add it to a separate kubeconfig (see the kubeconfig lab below).

Grant a namespace-scoped permission instead by binding the same ClusterRole with a
RoleBinding in one namespace:

```bash
kubectl create rolebinding pods-reader-dev --clusterrole=pods-reader \
  --user=ajet --namespace=default
```

To remove access, delete the binding (`kubectl delete clusterrolebinding
pods-readaccess`); the user/certificate still authenticates, but no longer has
permission.

### 3. ServiceAccount + Role + RoleBinding lab

Apply this to create the service account (or use `kubectl create serviceaccount
--help`):

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: pod-access-sa
  namespace: default
```

Create a Role that allows listing Pods:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  namespace: default
  name: pod-lister
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["list"]
```

Create a RoleBinding that grants that Role to the service account:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: pod-lister-binding
  namespace: default
subjects:
- kind: ServiceAccount
  name: pod-access-sa
  namespace: default
roleRef:
  kind: Role
  name: pod-lister
  apiGroup: rbac.authorization.k8s.io
```

Now create a Pod and assign that service account to it:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: kubectl-pod
  namespace: default
spec:
  serviceAccountName: pod-access-sa   # the service account from above
  containers:
    - name: kubectl
      image: bitnami/kubectl:latest
      command:
        - sleep
        - "3600"                      # keep the Pod running for the test
  restartPolicy: Never
```

All four manifests are in `04-kubernetes/rbac/config/`; apply them in order:

```bash
kubectl apply -f 04-kubernetes/rbac/config/sa.yaml \
  -f 04-kubernetes/rbac/config/role.yaml \
  -f 04-kubernetes/rbac/config/rolebinding.yaml \
  -f 04-kubernetes/rbac/config/pod.yaml
kubectl exec -it pod/kubectl-pod -- kubectl get pods
```

The Pod can list Pods because the `pod-lister` Role permits `list` on `pods`, and the
RoleBinding connects that Role to `pod-access-sa`. It cannot `get` a Pod (Role only
grants `list`) or create Pods — that is the point of exact verbs. `kubectl auth can-i`
shows the same result:

```bash
kubectl auth can-i list pods --as=system:serviceaccount:default:pod-access-sa
kubectl auth can-i get pods --as=system:serviceaccount:default:pod-access-sa
```

The first is `yes`, the second `no`. Note the `--as` format for ServiceAccounts:
`system:serviceaccount:<namespace>:<name>`.

To see the token and CA files inside the Pod (the inspect commands shown earlier):

```bash
kubectl exec -it pod/kubectl-pod -- ls -l /var/run/secrets/kubernetes.io/serviceaccount/
kubectl exec -it pod/kubectl-pod -- env | grep KUBERNETES_SERVICE
kubectl exec -it pod/kubectl-pod -- cat /var/run/secrets/kubernetes.io/serviceaccount/namespace
```

### 4. Mint and use a token manually

```bash
TOKEN=$(kubectl create token pod-access-sa --duration=30m)
kubectl create token pod-access-sa --duration=30m --bound-object-kind Pod --bound-object-name kubectl-pod
```

`--bound-object-kind/name` creates a token bound to a specific object (e.g. a Pod);
if that object is deleted the token becomes invalid. Use tokens in a kubeconfig or
`curl`:

```bash
APISERVER=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
CA=$(kubectl config view --raw --minify -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d)
curl --cacert <(printf '%s' "$CA") \
  -H "Authorization: Bearer $TOKEN" "$APISERVER/api/v1/namespaces/default/pods"
```

Expected: the API returns Pod list JSON (the Role grants `list`); with a token for
a ServiceAccount without that binding you get `403 Forbidden`.

> **Legacy long-lived token Secret (only if a tool requires it):**
> ```yaml
> apiVersion: v1
> kind: Secret
> metadata:
>   name: pod-access-sa-token
>   annotations:
>     kubernetes.io/service-account.name: pod-access-sa
> type: kubernetes.io/service-account-token
> ```
> Reading `.data.token` gives a token that does not expire automatically. Delete
> the Secret when no longer needed.

### 5. kubeconfig for the new user

```bash
kubectl config set-credentials ajet \
  --client-certificate=$PWD/ajet.crt --client-key=$PWD/ajet.key
kubectl config set-context ajet@minikube --cluster=minikube --user=ajet
kubectl --context=ajet@minikube get pods
kubectl --context=ajet@minikube auth can-i delete pods
```

Expected: `get pods` works (granted in step 2), `delete pods` returns `no`, and
commands like `kubectl get secrets` fail with `Forbidden`. To avoid touching your
main kubeconfig, use `--kubeconfig /tmp/ajet-config` with a separate file.

### 6. Clean up

```bash
kubectl delete -f 04-kubernetes/rbac/config/pod.yaml \
  -f 04-kubernetes/rbac/config/rolebinding.yaml \
  -f 04-kubernetes/rbac/config/role.yaml \
  -f 04-kubernetes/rbac/config/sa.yaml
kubectl delete clusterrolebinding pods-readaccess pod-access-sa 2>/dev/null || true
kubectl delete clusterrole pods-reader 2>/dev/null || true
kubectl config delete-context ajet@minikube 2>/dev/null || true
kubectl config delete-user ajet 2>/dev/null || true
rm -f ajet.key ajet.crt ajet.csr /tmp/ajet-config
```

### 7. Inspecting access in a live cluster

```bash
# Who am I?
kubectl auth whoami        # newer kubectl; or:
kubectl config view --minify -o jsonpath='{.contexts[0].context.user}'

# Can I do X? Also works with --as / --as-group
kubectl auth can-i --list
kubectl auth can-i create deployments -n default
kubectl auth can-i '*' '*' --as=ajet

# What is bound in this namespace / cluster?
kubectl get roles,rolebindings --all-namespaces
kubectl get clusterroles,clusterrolebindings
kubectl describe clusterrolebinding pods-readaccess
```

`kubectl auth can-i --list` outputs every verb/resource the current subject may
access — a quick least-privilege review tool.

## Skeptical Q&A

**Why use certificates instead of usernames/passwords for cluster users?**
Certificates are asymmetric, expire, carry group membership (`O=`), and never send a
reusable secret to the API server. Password/static-token files are deprecated or
lab-only because they are hard to rotate, easy to leak and do not expire.

**Why do I have to approve my own CSR? What if I forget?**
Only identities with `approve` on `certificatesigningrequests/approval` (typically
admins/controllers, not ordinary users) can approve CSRs. Pending CSRs consume no
access; an attacker who files a CSR for `CN=cluster-admin` cannot get it signed
without approval. Deny suspicious CSRs and audit them. Never grant ordinary users
CSR approval rights for the client signer.

**Why is `kubectl get users` empty or not a command?**
Because Kubernetes has no User object/API. Users exist only as authenticated
identities (cert subjects, tokens, OIDC claims). Create "users" by issuing
credentials and bindings; RBAC subjects are plain names.

**Why give a RoleBinding to a ClusterRole instead of creating a Role per namespace?**
Reuse: one `pods-reader` ClusterRole can be granted in namespace A to team A and in
namespace B to team B. It also avoids drift between copies. Use a ClusterRoleBinding
only when the permission must apply cluster-wide.

**Why is RBAC allow-only, with no deny rules?**
RBAC is evaluated as a union of allow rules; anything not allowed is denied. Deny
rules would make policy reasoning order-dependent and break additive composition.
If you need explicit deny or context-aware policy, combine RBAC with admission
policy (Kyverno/OPA Gatekeeper/ValidatingAdmissionPolicy).

**Why did a Pod with the default ServiceAccount still get 403?**
Every namespace's `default` ServiceAccount has no permissions except the legacy
`discovery`/`tokenreviews` bindings in some versions. Your app must use a dedicated
SA and a RoleBinding, or it has no API access. Also check you are hitting the right
namespace: RBAC for a Role only applies in its namespace.

**Why do service account tokens stop working after a while or when I cache them?**
Projected tokens are short-lived and rotated by the kubelet; the file content
changes in place. SDKs that read the file on each request work; code that reads the
token once at startup and stores it in memory fails after expiry. Use the official
client libraries' in-cluster config or re-read the token file.

**Why not create a long-lived token Secret for my CI/CD job?**
Long-lived tokens never expire and survive even if the operator forgets them. Use
`kubectl create token` with a short duration (and `--bound-object-*` when
appropriate), or workload identity federation/OIDC from the CI provider. Store any
static bootstrap token in a secret manager, not in Git.

**Why do users with `get secrets` or `pods/exec` have more power than it looks?**
Reading Secrets exposes ServiceAccount tokens and credentials; `pods/exec` and
`pods/attach` let you run code as the Pod's ServiceAccount or use its filesystem;
creating Pods lets you choose any ServiceAccount in the namespace (and mount
secrets). Treat these verbs as admin-level and scope them carefully.

**Why is my Ingress controller/operator given a ClusterRole?**
Cluster-scoped controllers must watch resources in all namespaces (Ingress,
Services, Secrets, CRDs) and update status across the cluster, which RoleBindings
cannot grant. Least privilege means granting only the API groups/resources/verbs
they need — see the controller ClusterRole in
[Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md) — not wildcards.

**Why use OIDC/cloud IAM instead of CSRs on managed clusters?**
Managed clusters (EKS/GKE/AKS) hide the control-plane CA and do not let you access
the API server signing flow directly; they integrate with cloud IAM/OIDC. CSR
approval remains useful for self-managed kubeadm/minikube labs and kubelet serving
certs. The RBAC model is identical either way.

**Why does my kubeconfig work for me but not for a teammate?**
It embeds a path to your client key/cert or a token. Sharing a kubeconfig shares
identity. Give each person their own credentials/context, or use exec plugins/OIDC
so credentials are short-lived and centrally revoked.

## Verify

```bash
# The signed certificate exists for the user and is signed by the cluster CA
openssl x509 -in ajet.crt -noout -subject -issuer -dates
kubectl get csr ajet 2>/dev/null || true

# The user is authenticated (and authorised only for what RBAC grants)
kubectl auth can-i list pods --as=ajet
kubectl auth can-i delete pods --as=ajet
kubectl get pods --as=ajet

# The service account pod uses its own identity
kubectl exec -it pod/kubectl-pod -- kubectl get pods
kubectl exec -it pod/kubectl-pod -- cat /var/run/secrets/kubernetes.io/serviceaccount/namespace
kubectl auth can-i list pods --as=system:serviceaccount:default:pod-access-sa

# kubeconfig knows your cluster
kubectl config view --minify
kubectl config get-contexts
```

Expected result: `--as=ajet` can list Pods but cannot delete them; the Pod's `exec`
lists Pods in its namespace; `--as=system:serviceaccount:default:pod-access-sa` gets
`yes` for `list` and `no` for `get`; and `kubectl config get-contexts` marks the
active context with `*`.

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| `x509: certificate signed by unknown authority` | kubeconfig has the wrong `certificate-authority` | `kubectl config view --minify`, compare CA with cluster CA | Use the cluster CA (or `--certificate-authority`); on Minikube `minikube update-context` |
| `Unauthorized` (401) after presenting a client cert | CSR not approved, expired cert, or CN/O mismatch | `openssl x509 -in ajet.crt -noout -subject -dates`; `kubectl get csr` | Approve it, decode `.status.certificate`, or reissue before expiry |
| `Unauthorized` with a ServiceAccount token | Token expired, wrong audience/issuer, SA deleted, or token file cached | `kubectl create token <sa> --duration=10m`; re-read token file; inspect API server `--service-account-issuer` | Mint a fresh token; fix code to re-read; recreate SA |
| `Forbidden` (403) for a user or Pod | No Role/ClusterRole bound to that subject, wrong namespace, or missing subresource verb | `kubectl auth can-i <verb> <resource> --as=<subject> -n <ns>`; `kubectl auth can-i --list --as=<subject>` | Create the binding with the needed verbs/resourceNames/apiGroups |
| `cannot list resource "pods"` from inside a Pod | Using the `default` service account or a missing RoleBinding | `kubectl auth can-i list pods --as=system:serviceaccount:<ns>:<sa>` | Set `serviceAccountName` and bind the Role |
| Token file missing in the container | `automountServiceAccountToken: false` or no service account | `kubectl get pod <p> -o yaml \| grep -i automount`; `kubectl describe pod` | Remove `automountServiceAccountToken: false` or mount token explicitly via projected volume |
| `--as=ajet` returns `Forbidden` for everything | Your own identity lacks the `impersonate` verb, or the user has no bindings yet | `kubectl auth can-i impersonate users` | Test with a kubeconfig using ajet's cert; keep impersonate for admins only |
| `kubectl` talks to the wrong cluster | `current-context` points elsewhere | `kubectl config get-contexts` | `kubectl config use-context <name>` or `--context` |
| No token in the ServiceAccount `secrets[0]` | Kubernetes 1.24+ no longer auto-creates token Secrets | `kubectl get sa <sa> -o yaml` | `kubectl create token <service-account-name>` or rely on projected token |
| `certificatesigningrequests ... is forbidden` | You lack approval permission | `kubectl auth can-i approve certificatesigningrequests` | Ask a cluster admin to approve/deny; do not grant broadly |
| User can still act after deleting their RoleBinding | Another binding grants the same permission (group/OIDC/system:masters) | `kubectl get clusterrolebindings,rolebindings -A -o wide` and inspect subjects | Remove all applicable bindings or rotate credentials if compromised |
| Pod uses default SA unexpectedly | `serviceAccountName` misspelled or SA in another namespace | `kubectl get pod <p> -o jsonpath='{.spec.serviceAccountName}'` | Create SA in the same namespace and reference exact name |

## Check yourself

1. Which certificate field becomes the Kubernetes username? — **CN**.
2. What does `O=developers` in a client cert become? — a **group** (bind RBAC to the group).
3. What status code means authentication failed vs authorization failed? — **401** vs **403**.
4. What is the subject name of a ServiceAccount `build` in namespace `ci`? — `system:serviceaccount:ci:build`.
5. Which RBAC object grants a ClusterRole only inside one namespace? — a **RoleBinding**.
6. Why can't `resourceNames` restrict `list`? — the API server must match every object; names are unknown at list time (and create body decides name).
7. Where does a Pod's projected ServiceAccount token live? — `/var/run/secrets/kubernetes.io/serviceaccount/token`.
8. What does `automountServiceAccountToken: false` do? — stops automatic token/CA projection for Pods that don't call the API.
9. What are the three kubeconfig sections? — `clusters`, `users`, `contexts` (plus `current-context`).
10. Why is a committed private key (`ajet.key`) dangerous? — anyone with it can authenticate as that user until expiry/revocation; rotate/regenerate and keep keys out of Git.

## References

- Official docs: [Certificates and certificate signing requests](https://kubernetes.io/docs/reference/access-authn-authz/certificate-signing-requests/)
- Official docs: [Certificates](https://kubernetes.io/docs/concepts/cluster-administration/certificates/)
- Official docs: [Kubernetes API access control](https://kubernetes.io/docs/concepts/security/controlling-access/)
- Official docs: [Using RBAC Authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- Official docs: [Service Accounts](https://kubernetes.io/docs/concepts/security/service-accounts/)
- Official docs: [Managing Service Accounts](https://kubernetes.io/docs/reference/access-authn-authz/service-accounts-admin/)
- Official docs: [Configure Service Accounts for Pods](https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/)
- Official docs: [Organizing cluster access using kubeconfig files](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/)
- Official docs: [Authenticating](https://kubernetes.io/docs/reference/access-authn-authz/authentication/)
- Official docs: [Admission Control](https://kubernetes.io/docs/reference/access-authn-authz/admission-controllers/)
- Related guide: [Installation and cluster lifecycle](../../installation/docs/02-installation-and-cluster-lifecycle.md) · [Architecture](../../architecture/docs/01-architecture.md) · [ConfigMaps and Secrets](../../configuration/docs/04-configmaps-and-secrets.md) · [Ingress, TLS and Gateway API](../../ingress/docs/08-ingress-tls-gateway.md)
