# argocd-admin

This chart reduces duplicated Argo CD admin objects for a single Argo CD instance managing a subset of your cluster fleet.

It focuses on two repetitive objects:

- `AppProject`: define an organization once, then generate one project for this Argo CD instance with cluster destinations selected by labels.
- `ExternalSecret`: define shared repository credential templates once, then generate one Argo CD repository secret per repository registration in this instance.

## Model

The chart uses five main inventories in `values.yaml`:

- `instance`: the Argo CD instance this release targets and the namespace where objects are created.
- `clusters`: the clusters managed by this Argo CD instance, including the Argo CD cluster name and labels.
- `repoTemplates` and `repoRegistrations`: reusable External Secret wiring plus concrete Git repository URLs.
- `organizations`: a higher-level project definition that expands into AppProjects for this Argo CD instance.
- `global`: optional naming and labeling overrides.

The default sample models:

- `1` Argo CD instance: `central`
- `4` repository registrations from one GitLab domain
- `7` clusters managed by that instance
- `3` organization-level project definitions with shared RBAC and rule-based namespace targeting

## How projects are generated

For each `organizations.<name>` entry, the chart:

1. Finds clusters in this release whose labels match one or more named `rules.<rule>.selector` entries.
2. Builds one `AppProject` in `instance.namespace`.
3. Unions the namespaces from all matching rules for each cluster.
4. Creates one destination entry for each selected cluster and each allowed namespace.

This keeps the project model map-shaped where possible:

- `organizations` is a dictionary keyed by org name
- `rules` is a dictionary keyed by rule name
- `selector` is a dictionary of required cluster label matches
- `clusters` is a dictionary of explicit cluster-name matches
- `all: true` matches every cluster in the current values file
- `namespaces` remains a list because order is unimportant but multiplicity is real

The chart emits `spec.destinations[].name` by default, not `server`. If omitted, the cluster inventory key is used as the destination name.

## How repository secrets are generated

For each `repoRegistrations.<name>` entry, the chart:

1. Looks up the shared credential wiring from `repoTemplates.<template>`.
2. Builds one `ExternalSecret` in `instance.namespace`.
3. Writes an Argo CD repository secret labeled with `argocd.argoproj.io/secret-type=repository`.

This lets you reuse the same remote secret refs and secret data across many GitLab hosts while only changing the repository URL.

## Repo templates

`repoTemplates` are reusable blueprints for repository External Secrets. A repo registration points at one template with:

```yaml
repoRegistrations:
  corpPlatformApps:
    url: https://gitlab.corp.example.com/platform/apps.git
    template: gitlabHttps
```

That means:

- use `https://gitlab.corp.example.com/platform/apps.git` as the Argo CD repository URL
- inherit credential wiring and static secret fields from `repoTemplates.gitlabHttps`

In the sample values, `gitlabHttps` defines:

- static Argo CD repository secret fields such as `type: git`
- GitLab-specific auth flags such as `forceHttpBasicAuth: "true"`
- External Secrets remote refs for `username` and `password`

### Template contract

A `repoTemplates.<name>` entry supports these fields:

- `refreshInterval`: optional ExternalSecret refresh interval for repos using this template
- `secretStoreRef`: optional override for the default secret store
- `secretData`: static key/value pairs written into the generated Argo CD repository secret
- `remoteRefs`: map of secret keys to External Secrets `remoteRef` lookups

Example:

```yaml
repoTemplates:
  gitlabHttps:
    secretData:
      type: git
      forceHttpBasicAuth: "true"
    remoteRefs:
      username:
        key: shared/gitlab/repository-creds
        property: username
      password:
        key: shared/gitlab/repository-creds
        property: token
```

### Registration contract

A `repoRegistrations.<name>` entry supports these fields:

- `url`: required repository URL
- `template`: required template name from `repoTemplates`
- `targetName`: optional generated Kubernetes Secret name override
- `secretData`: optional per-repo static fields that override template keys
- `remoteRefs`: optional per-repo additional credential refs

### Inheritance rules

When the chart renders a repo registration:

1. `secretStoreRef` starts with `externalSecrets.secretStoreRef` and applies any template override.
2. `secretData` starts with template values, then repo-level `secretData` overrides matching keys.
3. `remoteRefs` from the template are emitted first, then any repo-level `remoteRefs` are appended.

This lets you define the auth pattern once and only vary the repository URL, unless a specific repo needs different behavior.

### When to add another template

Add another `repoTemplates` entry when the auth pattern or Argo CD secret shape changes, for example:

- `gitlabSsh` for SSH keys instead of username/password
- `githubApp` for GitHub App credentials
- `ociHelm` for OCI-based Helm repository registration

## Example organization

```yaml
organizations:
  platform:
    description: Shared platform project definition
    rules:
      prod:
        selector:
          environment: prod
        namespaces:
          - platform-system
          - platform-apps
      eu:
        selector:
          environment: prod
          region: eu
        namespaces:
          - platform-eu
      tools:
        clusters:
          corp-prod-03: true
        namespaces:
          - platform-tools
    sourceRepoRefs:
      - corpPlatformApps
    namespaceResourceBlacklist:
      - group: cilium.io
        kind: CiliumNetworkPolicy
    roles:
      - name: read-only
        groups: [platform:viewers]
        policies:
          - p, proj:platform:read-only, applications, get, platform/*, allow
```

## Render

```bash
helm template admin ./argocd-admin-chart
```

Deploy this chart once per Argo CD instance. For your environment, create one values file per instance with that instance's namespace, cluster names, GitLab repos, and organization RBAC groups.
