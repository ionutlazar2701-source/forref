// Identity logged at boot so a simulator trace can be matched to a commit.
// For this uncommitted preview BUILD_REV identifies the last committed base before OFFICIATE 1.0.150.
// Device App and Side Service both import this module, so one package has one id.
export const BUILD_NAME = "watch-operational-150";
export const BUILD_REV = "40ccb34d837c838bf8b93ce0feb1758bb1352484";
export const BUILD_VERSION = "1.0.150";
export const BUILD_CODE = 150;

export function bootLine() {
  return "FORREF_LIVE002_BOOT build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE + "!";
}

export function deviceBuildLine() {
  return "FORREF_PROVISION tx=device-build build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE;
}

export function sideBuildLine() {
  return "FORREF_PROVISION tx=side-build build=" + BUILD_NAME + " rev=" + BUILD_REV + " version=" + BUILD_VERSION + " code=" + BUILD_CODE;
}
