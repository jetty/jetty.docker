# Maintaining this Repo

## Regenerating the Images

```shell
./update.sh        # or: make update
```

- Writes every `<base>/<version>/<tag>/Dockerfile` from the `baseDockerfile-*` templates.
- Edit the templates, never a generated file.
- Each series resolves to its newest release on Maven Central.
- The `FROM` tag is read back out of the old Dockerfile, so a hand edit survives.

## Generating the Library File

```shell
./generate-stackbrew-library.sh        # or: make library
```

- Writes the file docker-library consumes as `library/jetty`, on stdout.
- Commit the image directories first. Each entry's `GitCommit` comes from `git log`.
- `defaultVersions` decides which series owns the unversioned tags such as `12` and `latest`.
  It is edited by hand, and nothing else chooses it.
- An `arches` file in an image directory sets that entry's `Architectures` line.

## Adding or Removing an Image

```shell
mkdir -p eclipse-temurin/12.2
cp -a eclipse-temurin/12.1/jdk21 eclipse-temurin/12.2/jdk21
$EDITOR eclipse-temurin/12.2/jdk21/Dockerfile     # set the FROM tag
./update.sh
```

- Copy the nearest existing image directory, whether you are adding a series, a JDK or an
  OS variant. `mkdir -p` the parent first, `cp` will not create it.
- Edit the `FROM` line to the base image tag you want. This is the step that bites.
  `update.sh` writes that tag back, so the edit survives. Forget it and the new directory
  silently ships the tag you copied from.
- Add or trim an `arches` file when the base image is not amd64 and arm64v8.
- Removing an image is `git rm -r` on its directory.

## Staged Release Testing

```shell
./stagedReleaseTester.sh 12.1.17
```

- Rewrites the Dockerfiles to point at a staged release in the internal Nexus.
- Runs offline. It only writes the URL into `ENV JETTY_TGZ_URL`; nothing is fetched until an
  image is built.
- Commit, push to a branch, and let CI build it. The Nexus only resolves from inside the cluster.
- Never on master. Those Dockerfiles name a release that is not yet published.

## Showing What Is Built

```shell
./showVersions.sh
```

- Lists the image directories grouped by the Jetty version their Dockerfile pins.
