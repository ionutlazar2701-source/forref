export function assessPersistence(statAttempts, inspection) {
  const attempts = Array.isArray(statAttempts) ? statAttempts : []
  const hit = attempts.find((item) => item && item.exists === true && item.size > 0)
  if (!hit) {
    return {
      ok: false,
      reason: 'file-missing-or-empty',
      attempts,
    }
  }
  if (!inspection || !(inspection.bytesRead > 0)) {
    return {
      ok: false,
      reason: 'file-unreadable',
      path: hit.path,
      size: hit.size,
      attempts,
    }
  }
  return {
    ok: true,
    path: hit.path,
    size: hit.size,
    bytesRead: inspection.bytesRead,
    headerHex: inspection.headerHex || '',
    classification: inspection.classification || null,
    attempts,
  }
}
