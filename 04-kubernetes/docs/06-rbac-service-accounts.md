# RBAC, Service Accounts and kubeconfig

> **Status:** imported · **Source:** Google Docs — "K8 guide" · **Last tested:** — · **Applies to:** Kubernetes (minikube)
> **Files:** `04-kubernetes/configs/rbac/` (ServiceAccount, Role, RoleBinding, Pod)

## Goal

Understand who can do what in a cluster and why: how Kubernetes authenticates a user
with a certificate, how RBAC authorises it, how a ServiceAccount gives a Pod an
identity and a token, and how the kubeconfig file ties clusters, users and contexts
together.

## Prerequisites

- A running cluster where you can use `kubectl` with admin rights (see
  [Installation with Minikube](02-installation-minikube.md))
- `openssl` and `base64` on your machine
- Basic familiarity with TLS certificates (public key, private key, CA)

## Steps

### 1. Certificates, briefly

Just as Linux has users, Kubernetes has users — and permissions for those users.
Kubernetes authenticates with **certificates** and authorises with **Role-Based Access
Control (RBAC)**. Before going further, it helps to be clear on what a certificate is.

A certificate is essentially a **public key** plus some data about the owner — an
alias/identifier name, validity, and the intended usage — with a **signature** over
that data made with the owner's private key.

How that authenticates you:

- You present your certificate (it is public). The other side uses it to verify that
  the certificate really corresponds to the private key you hold.
- Certificates are normally signed by a **root certificate** that the system already
  trusts. Most computers ship with a set of trusted root public keys; this creates a
  **chain of trust**.
- If you made up your own root, it would not be recognised anywhere, because its
  public key is not pre-installed on other systems.

Kubernetes keeps its own root — the cluster CA. That is why an admin has to sign your
certificate for the cluster to trust you.

### 2. Create a user in Kubernetes

The flow: generate a private key → generate a certificate signing request (CSR) →
send the CSR to Kubernetes as a `CertificateSigningRequest` object → the cluster admin
approves it → the API server signs it with the cluster CA → you get a certificate that
the cluster trusts.

```bash
# The user's private key
openssl genrsa -out ajet.key 2048

# A CSR whose Common Name (CN) is the user's name
openssl req -new -key ajet.key -out ajet.csr -subj "/CN=ajet"

# Base64 single-line encode the CSR for the manifest
cat ajet.csr | base64 | tr -d '\n'
```

Submit the CSR:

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
specify the correct usage when creating a certificate.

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
what the user is allowed to do.

### 3. Authorization with RBAC

Two objects matter:

- **ClusterRole** (or namespace-scoped Role) — names the verbs (`get`, `list`,
  `watch`, `delete`, …) allowed on which resources.
- **ClusterRoleBinding** (or RoleBinding) — associates that role with the user. This
  is the bridge between authentication and authorisation.

```bash
# A cluster-wide role that can read Pods
kubectl create clusterrole test --verb=get,list,watch --resource=pods

# Bind it to the user ajet
kubectl create clusterrolebinding pods-readaccess --clusterrole=test --user=ajet
```

Test it by acting as that user:

```bash
kubectl get pods --as=ajet
kubectl auth can-i list pods --as=ajet
```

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
| ClusterRole | RoleBinding | Limited to a specific namespace |

So far the subject has been a human user. What if you want to give an application
running in a Pod access to Kubernetes? That is what a **ServiceAccount** is for.

### 4. Service accounts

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
the namespace's `default` ServiceAccount, and the service account token is mounted
into the Pod so it can reach the API.

#### Example: a service account for a Pod

Apply this to create the service account (or use `kubectl create serviceaccount --help`):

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

Test that the identity works:

```bash
kubectl apply -f sa.yaml -f role.yaml -f rolebinding.yaml -f pod.yaml
kubectl exec -it pod/kubectl-pod -- kubectl get pods
```

The Pod can list Pods because the `pod-lister` Role permits `list` on `pods`, and the
RoleBinding connects that Role to `pod-access-sa`.

### 5. Service account tokens

A ServiceAccount token is a **JWT (JSON Web Token)** used by Pods to authenticate to
the Kubernetes API server. Every service account has a corresponding token so that
applications running in a Pod can authenticate and interact with the API securely.

#### How the tokens work

- **ServiceAccount creation** — when a service account is created, Kubernetes
  generates a token for it, stored as a Secret and associated with the service
  account.
- **Mounting into Pods** — the token (with CA data) is automatically mounted into any
  Pod that uses the service account, by default at
  `/var/run/secrets/kubernetes.io/serviceaccount/token`. The Pod uses it to
  authenticate to the API server.
- **Roles and permissions** — the service account is associated with permissions via
  RBAC. Those roles define what the Pod may do (read Pods, write Services, …).
- **JWT format** — a JWT has three parts:
  - **Header** — metadata about the token (type, signing algorithm).
  - **Payload** — the claims: the service account's name and namespace, and its
    identity, e.g. `system:serviceaccount:<namespace>:<name>`.
  - **Signature** — verifies integrity and authenticity; signed by a
    Kubernetes-issued key.
- **Expiry** — legacy long-lived tokens do not expire by default. (Bound tokens,
  described below, do have a lifetime.) Long-lived tokens are a security risk if not
  handled carefully.
- **Authentication** — when a Pod calls the API server it sends the token in the
  `Authorization` header:

  ```text
  Authorization: Bearer <service-account-token>
  ```

  The API server validates the token, checks the permissions, and allows or denies
  the request.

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
   - Kubernetes generates/projects a token for that service account and mounts it at
     `/var/run/secrets/kubernetes.io/serviceaccount/token`.
2. **The Pod calls the Kubernetes API**
   - To list Pods in its namespace, it sends a request with the mounted token in the
     `Authorization: Bearer <service-account-token>` header.
3. **The API server verifies the token**
   - It checks the signature to confirm the token is authentic.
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
# 1. Retrieve the token from the service account's Secret
kubectl get secret \
  "$(kubectl get serviceaccount <service-account-name> -o=jsonpath='{.secrets[0].name}')" \
  -o=jsonpath='{.data.token}' | base64 --decode

# 2. Call the API server with it
curl -k -H "Authorization: Bearer <your-token>" https://<k8s-api-server>/api/v1/pods
```

Replace `<your-token>` with the decoded token and `<k8s-api-server>` with the API
server address (or use a `kubectl get pods` with the token in a kubeconfig).

> **Note:** since Kubernetes 1.24 ServiceAccounts no longer get a long-lived token
> Secret automatically. Either create one explicitly
> (`kubectl create token <service-account-name>`), or request a time-limited token,
> which is also what the Pod mount uses by default.

#### Token expiry and rotation

- **Expiration** — in Kubernetes 1.24 and later, service account tokens can have a
  limited lifetime. This is configured with the API server flags
  `--service-account-issuer` and `--service-account-signing-key-file`.
- **Rotation** — tokens are rotated periodically by Kubernetes when configured to do
  so. Long-lived tokens (the legacy default) do not expire automatically.

### 6. kubeconfig: clusters, users and contexts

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

The default path is `$HOME/.kube/config`. A kubeconfig has three sections —
`clusters`, `contexts`, `users` — plus `current-context`.

#### Clusters

Defines the clusters: where their API server is, and the CA data used to verify it.
Each entry tells kubectl where and how to connect to one cluster.

Key fields:

- **Name** — a unique identifier for the cluster.
- **Server** — URL of the API server, e.g. `https://<API_SERVER_IP>:6443`.
- **Certificate authority** — the CA certificate used to verify the API server's TLS
  certificate.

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
  - **Token** — token-based authentication
  - **Username and password** — basic auth (rare, not recommended)
  - **Exec plugin** — fetches credentials dynamically (e.g. AWS IAM authenticator,
    GCP)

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
using a bearer token.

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
```

## Verify

```bash
# The signed certificate exists for the user
kubectl get csr ajet

# The user is authenticated (and authorised only for what RBAC grants)
kubectl auth can-i list pods --as=ajet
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
`yes`; and `kubectl config get-contexts` marks the active context with `*`.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `x509: certificate signed by unknown authority` | kubeconfig has the wrong `certificate-authority` | Use the cluster CA (or `--certificate-authority`); on Minikube `minikube update-context` |
| `Unauthorized` after presenting a client cert | CSR not approved, or CN does not match the user | `kubectl get csr`; approve it and decode `.status.certificate` |
| `Forbidden` for a user or Pod | No Role/ClusterRole bound to that subject | `kubectl auth can-i <verb> <resource> --as=<subject>`, then create the binding |
| `cannot list resource "pods"` from inside a Pod | Using the `default` service account or a missing RoleBinding | Set `serviceAccountName` and bind the Role |
| Token file missing in the container | `automountServiceAccountToken: false` or no service account | Check the Pod spec; the mount is on by default |
| `--as=ajet` returns `Forbidden` for everything | Your own identity lacks the `impersonate` verb, or the user has no bindings yet | Test with a kubeconfig using ajet's cert; grant only the `impersonate` verb to admins |
| `kubectl` talks to the wrong cluster | `current-context` points elsewhere | `kubectl config get-contexts`, `kubectl config use-context <name>` |
| No token in the ServiceAccount `secrets[0]` | Kubernetes 1.24+ no longer auto-creates token Secrets | `kubectl create token <service-account-name>` |

## References

- Official docs: [Certificates and certificate signing requests](https://kubernetes.io/docs/reference/access-authn-authz/certificate-signing-requests/)
- Official docs: [Certificates](https://kubernetes.io/docs/concepts/cluster-administration/certificates/)
- Official docs: [Kubernetes API access control](https://kubernetes.io/docs/concepts/security/controlling-access/)
- Official docs: [Using RBAC Authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- Official docs: [Service Accounts](https://kubernetes.io/docs/concepts/security/service-accounts/)
- Official docs: [Managing Service Accounts](https://kubernetes.io/docs/reference/access-authn-authz/service-accounts-admin/)
- Official docs: [Organizing cluster access using kubeconfig files](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/)
- Official docs: [Authenticating](https://kubernetes.io/docs/reference/access-authn-authz/authentication/)
- Related guide: [Installation with Minikube](02-installation-minikube.md) · [Architecture](01-architecture.md)
