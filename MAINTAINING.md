# Maintaining this Repo

## Regenerating the Images

```shell
./update.sh        # or: make update
```

- Writes every `<base>/<version>/<tag>/Dockerfile` from the `baseDockerfile-*` templates.
- Edit the templates, never a generated file. The `FROM` tag is the one exception, read back
  out of the old Dockerfile so a hand edit survives.
- Each series resolves to its newest release on Maven Central.

## Generating the Library File

```shell
./generate-stackbrew-library.sh        # or: make library
```

- Writes the file docker-library consumes as `library/jetty`, on stdout.
- Commit the image directories first. Each entry's `GitCommit` comes from `git log`.
- `defaultVersions` holds one series per major line and decides which owns bare tags like `12`.
  Append a new major line rather than replacing the entry, or the old line loses its tags.
- `defaultJdk` and `defaultImage` choose which variant owns `latest`.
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
- Removing an image is `git rm -r` on its directory. If it supplied a default, update
  `defaultJdk` or `defaultVersions` with it, or the library file exits 1.
- A series added before its first release stays on the version it was copied from, and the
  library file then exits 1 with its tags claimed by the new directory.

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
