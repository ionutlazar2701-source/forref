// Identity logged at boot so a simulator trace can be matched to a commit.
// For this uncommitted preview BUILD_REV identifies the last committed base before the 1.0.155 distance display change.
// Device App and Side Service both import this module, so one package has one id.
export const BUILD_NAME = "watch-operational-155";
export const BUILD_REV = "9676046b962370f0d3222f932ef82713c8f225d8";
export const BUILD_VERSION = "1.0.155";
export const BUILD_CODE = 155;

export function bootLine() {
  return "FORREF_LIVE002_BOOT build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE + "!";
}

export function deviceBuildLine() {
  return "FORREF_PROVISION tx=device-build build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE;
}

export function sideBuildLine() {
  return "FORREF_PROVISION tx=side-build build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE;
}
