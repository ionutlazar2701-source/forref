// Identity logged at boot so a simulator trace can be matched to a commit.
// For this uncommitted preview BUILD_REV identifies the 1.0.135 patch base.
// Device App and Side Service both import this module, so one package has one id.
export const BUILD_NAME = "watch-operational-136";
export const BUILD_REV = "0da17e113b4983e2332bd0dd1b4eb6a9e051070b";
export const BUILD_VERSION = "1.0.136";
export const BUILD_CODE = 136;

export function bootLine() {
  return "FORREF_LIVE002_BOOT build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE + "!";
}

export function deviceBuildLine() {
  return "FORREF_PROVISION tx=device-build build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE;
}

export function sideBuildLine() {
  return "FORREF_PROVISION tx=side-build build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE;
}
