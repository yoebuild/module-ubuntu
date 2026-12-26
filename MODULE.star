module_info(
    name = "ubuntu",
    description = "Wraps Ubuntu's package feeds as yoe units, and ships an Ubuntu/glibc-side build toolchain (toolchain-ubuntu-26.10). Ubuntu shares Debian's apt/dpkg repository format, so it uses the same apt_feed() builtin with distro = \"ubuntu\". The Ubuntu release pinned below MUST match the FROM ubuntu:<release> in containers/toolchain-ubuntu-26.10/Dockerfile — packages from these feeds are ABI- and signing-key-coupled to the toolchain libc.",
)

# Ubuntu shares Debian's apt/dpkg repository format, so it is wrapped
# with the same apt_feed() builtin rather than a bespoke one. Each
# call registers a synthetic module named "<parent>.<component>", so
# consumers reference packages via "ubuntu.main" in prefer_modules.
# Neither the suite nor the codename appears in the module identity.
#
# suite vs codename: `suite` is the dists/<suite> path segment the feed
# fetches from, and `codename` is the release the packages are built
# for. They are the same string for these feeds because they serve the
# base archive directly, but they are not the same kind of value — a
# release is also reachable under moving aliases, its security and
# updates pockets are suffixed suites of that same release, and a
# vendor overlay repo may name its channel anything. yoe requires every
# apt feed in an Ubuntu closure to agree on the codename (the libc ABI
# depends on it) while leaving suites free to differ.
#
# Units materialize lazily as the runtime closure references them —
# declaring a feed costs one Starlark call and the checked-in Packages
# text per arch, not tens of thousands of .star files. The distro =
# "ubuntu" kwarg is stamped on every unit apt_feed synthesizes; that is
# its own distro in yoe's resolver (so Ubuntu and Debian closures don't
# collide), while sharing the apt/dpkg/glibc rootfs-assembly backend
# that yoe applies to the whole apt family. Ubuntu images set
# distro = "ubuntu" to match.
#
# SPLIT MIRRORS. Ubuntu serves its architectures from two hosts:
# amd64/i386 live on http://archive.ubuntu.com/ubuntu, while arm64 and
# the other ports arches live on http://ports.ubuntu.com/ubuntu-ports.
# Debian's single mirror serves every arch, so apt_feed defaults to
# one `url`; the optional arch_urls map overrides the base URL per
# yoe-canonical arch so a single Ubuntu feed can span both hosts. The
# override applies both to `yoe update-feeds` (where each arch's
# Packages.gz is fetched) and to the per-deb download URL at build time.
# The InRelease is fetched once from `url` for signature verification —
# both mirrors ship an InRelease signed by the same archive key.
#
# Each component also declares the release's security and updates
# pockets (`extends`): lookups pick the highest version across the
# three, as apt does. Ubuntu freezes the release suite on release day,
# so every later fix arrives through these pockets.
#
# To refresh the in-tree Packages files from upstream after Ubuntu
# ships a point release or security update, run `yoe update-feeds` in
# this module's root. That fetches the feed's InRelease, verifies the
# signature against keys/ubuntu-archive-keyring.gpg, applies the
# fingerprint allow-list to any new key, and atomically rewrites
# feeds/<component>/<arch>/Packages.

_UBUNTU_MIRROR = "http://archive.ubuntu.com/ubuntu"
_UBUNTU_PORTS = "http://ports.ubuntu.com/ubuntu-ports"
_UBUNTU_CODENAME = "stonking"

def _component(component):
    apt_feed(
        name = component,
        distro = "ubuntu",
        url = _UBUNTU_MIRROR,
        arch_urls = {
            "arm64": _UBUNTU_PORTS,
        },
        suite = _UBUNTU_CODENAME,
        codename = _UBUNTU_CODENAME,
        component = component,
        arches = ["amd64", "arm64"],
        index = "feeds/" + component,
        keyring = "keys/ubuntu-archive-keyring.gpg",
    )
    for pocket in ["security", "updates"]:
        apt_feed(
            name = component + "-" + pocket,
            distro = "ubuntu",
            url = _UBUNTU_MIRROR,
            arch_urls = {
                "arm64": _UBUNTU_PORTS,
            },
            suite = _UBUNTU_CODENAME + "-" + pocket,
            codename = _UBUNTU_CODENAME,
            component = component,
            arches = ["amd64", "arm64"],
            index = "feeds/" + component + "-" + pocket,
            keyring = "keys/ubuntu-archive-keyring.gpg",
            extends = component,
        )

_component("main")
_component("universe")
_component("restricted")
_component("multiverse")
