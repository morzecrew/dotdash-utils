#!/bin/sh
# Run in the registry's container before every start of the registry, by the
# image's own busybox. It refuses to start the registry while htpasswd holds no
# bcrypt line, the only kind the registry takes. Then, once, it puts the image
# the `image` parameter names into the registry's storage, laid out as a push
# leaves it: one layer of 1 to 4 MiB of random bytes, so its size and digests
# differ on every install, with a config as BuildKit writes one.
set -eu

# shellcheck disable=SC2016 # a bcrypt hash's $ signs, not expansions
grep -Eq '^[^:#[:space:]]+:\$2[aby]\$[0-9]{2}\$' /run/secrets/htpasswd || {
	echo "registry: htpasswd holds no <user>:<bcrypt hash> line, as htpasswd -nB <user> makes" >&2
	exit 1
}

image=${SEED_IMAGE:?}
printf '%s\n' "$image" | grep -Eq '^[a-z0-9]+([._-][a-z0-9]+)*(/[a-z0-9]+([._-][a-z0-9]+)*)*:[A-Za-z0-9_][A-Za-z0-9._-]{0,127}$' || {
	echo "registry: image must be <repository>:<tag>, such as team/api:1.4.2, not $image" >&2
	exit 1
}
repo=${image%:*}
tag=${image##*:}
name=${repo##*/}
v2=/var/lib/registry/docker/registry/v2
dir=$v2/repositories/$repo
[ ! -f "$dir/_manifests/tags/$tag/current/link" ] || exit 0

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sum() { sha256sum "$1" | cut -d' ' -f1; }
size() { wc -c <"$1" | tr -d ' '; }
link() { mkdir -p "$1" && printf 'sha256:%s' "$2" >"$1/link"; }
# put <file> <where under the repository its link goes>: the blob, and its link.
put() {
	digest=$(sum "$1")
	blob=$v2/blobs/sha256/$(printf %.2s "$digest")/$digest
	mkdir -p "$blob" && cp "$1" "$blob/data"
	link "$dir/$2/sha256/$digest" "$digest"
}

mkdir -p "$work/root/usr/local/bin"
kib=$(($(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 3072 + 1024))
head -c $((kib * 1024)) /dev/urandom >"$work/root/usr/local/bin/$name"
chmod 755 "$work/root/usr/local/bin/$name"
tar -C "$work/root" -cf "$work/layer.tar" usr
gzip -n -c "$work/layer.tar" >"$work/layer"
case $(uname -m) in aarch64 | arm64) arch=arm64 ;; *) arch=amd64 ;; esac
now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
printf '{"architecture":"%s","config":{"Entrypoint":["/usr/local/bin/%s"],"Env":["PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"]},"created":"%s","history":[{"created":"%s","created_by":"COPY %s /usr/local/bin/%s # buildkit","comment":"buildkit.dockerfile.v0"}],"os":"linux","rootfs":{"type":"layers","diff_ids":["sha256:%s"]}}' \
	"$arch" "$name" "$now" "$now" "$name" "$name" "$(sum "$work/layer.tar")" >"$work/config"
printf '{"schemaVersion":2,"mediaType":"application/vnd.oci.image.manifest.v1+json","config":{"mediaType":"application/vnd.oci.image.config.v1+json","digest":"sha256:%s","size":%s},"layers":[{"mediaType":"application/vnd.oci.image.layer.v1.tar+gzip","digest":"sha256:%s","size":%s}]}' \
	"$(sum "$work/config")" "$(size "$work/config")" "$(sum "$work/layer")" "$(size "$work/layer")" >"$work/manifest"

put "$work/layer" _layers
put "$work/config" _layers
put "$work/manifest" _manifests/revisions
link "$dir/_manifests/tags/$tag/index/sha256/$digest" "$digest"
link "$dir/_manifests/tags/$tag/current" "$digest"
echo "registry: holds $image"
