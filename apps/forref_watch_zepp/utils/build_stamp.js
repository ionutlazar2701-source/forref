// Identity logged at boot so a simulator trace can be matched to a commit.
// For this uncommitted preview BUILD_REV identifies the last committed base before Train 1.0.140.
// Device App and Side Service both import this module, so one package has one id.
export const BUILD_NAME = "watch-operational-140";
export const BUILD_REV = "e7db20255e1ad0d90b006bab82181296fa22b7d2";
export const BUILD_VERSION = "1.0.140";
export const BUILD_CODE = 140;

export function bootLine() {
  return "FORREF_LIVE002_BOOT build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE + "!";
}

export function deviceBuildLine() {
  return "FORREF_PROVISION tx=device-build build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE;
}

export function sideBuildLine() {
  return "FORREF_PROVISION tx=side-build build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE;
}
