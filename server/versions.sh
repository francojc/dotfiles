# shellcheck shell=bash disable=SC2034
# Pinned upstream releases for server/install.sh. To upgrade: change the version,
# then the checksums (GitHub shows a sha256 digest beside each release asset).

BOB_VERSION=v4.3.0
YAZI_VERSION=v26.9.1
ATUIN_VERSION=v18.29.0
BLESH_VERSION=20261031+1529427
BLESH_SHA=d80197ac0733872d1795134df8cd252d07f49813996312da0e40827e9abc451c
TMUX_NAVIGATOR_REV=fb217852efb294a50a10507fc8d53709696b6e23

case $(uname -m) in
  x86_64)
    BOB_ASSET=bob-linux-x86_64
    BOB_SHA=5c8fa75c47d53062d121284be6fe0c6ede37ad722722170411b0056b991b62e0
    YAZI_ASSET=yazi-x86_64-unknown-linux-musl
    YAZI_SHA=9b9c39decccf8cb0ff53a7d637d38f8a79d93bbd0099f4ea9c619ef6bb392f5d
    ATUIN_ASSET=atuin-x86_64-unknown-linux-musl
    ATUIN_SHA=69b19c4b4eed11dcea413d1b43364cb0b31b649b9fc82ebd16d55b1f7e03eb74
    ;;
  aarch64)
    BOB_ASSET=bob-linux-arm
    BOB_SHA=63d541d4f2d68d6e68e9ff61e5c995c699fe9392ac6105efdb9a41a87e421c2d
    YAZI_ASSET=yazi-aarch64-unknown-linux-musl
    YAZI_SHA=dd569daecaae914185f295634109295ccd25c1b42b02eb89a74f651970024f2e
    ATUIN_ASSET=atuin-aarch64-unknown-linux-musl
    ATUIN_SHA=1bd68ef35b39188d004664b5a66227f7fe2c73b599fdf5b4dfca0589fccd7b3c
    ;;
  *)
    echo "unsupported architecture: $(uname -m)" >&2
    exit 1
    ;;
esac
