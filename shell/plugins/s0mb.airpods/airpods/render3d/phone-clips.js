.pragma library
// Handoff clips (60 fps). Pose: yaw/tilt (deg), pop (scale), lift, screen 0..1,
// glow 0..1 (laptop light bar). Each clip names its device ("phone"/"laptop").
var FPS = 60
var REST = { yaw: -14, tilt: 4 }
function clamp(t) { return Math.max(0, Math.min(1, t)) }
function outCubic(t) { t = clamp(t); return 1 - Math.pow(1 - t, 3) }
function inCubic(t) { t = clamp(t); return t * t * t }
function outBack(t, s) { t = clamp(t); s = s || 1.4; var u = t - 1; return 1 + (s + 1) * u * u * u + s * u * u }

var clips = []
// audio → iPhone: phone whips in from edge-on, pops past full size and settles; screen wakes
clips.push({ key: "phone-in", device: "phone", dur: 0.85, pose: function(t) {
  var a = outBack(t / 0.72, 1.25), b = outCubic(t / 0.6)
  return { yaw: -95 + (REST.yaw + 95) * a, tilt: 16 + (REST.tilt - 16) * b,
           pop: 0.72 + 0.28 * outBack(t / 0.6, 1.6), lift: -16 * (1 - b),
           screen: outCubic((t - 0.28) / 0.4) } } })
// audio → PC: screen sleeps while the phone spins away and shrinks
clips.push({ key: "phone-out", device: "phone", dur: 0.55, pose: function(t) {
  var e = inCubic(t / 0.55)
  return { yaw: REST.yaw + (80 - REST.yaw) * e, tilt: REST.tilt + 8 * e,
           pop: 1 - 0.22 * e, lift: -10 * e, screen: 1 - outCubic(t / 0.3) } } })
// audio → PC: his MSI, closed, swings in flat from edge-on and the red light bar wakes
var LAP = { yaw: -20, tilt: -48 }
clips.push({ key: "laptop-in", device: "laptop", dur: 0.85, pose: function(t) {
  var a = outBack(t / 0.72, 1.2), b = outCubic(t / 0.6)
  return { yaw: -90 + (LAP.yaw + 90) * a, tilt: -18 + (LAP.tilt + 18) * b,
           pop: 0.74 + 0.26 * outBack(t / 0.6, 1.5), lift: -8 * (1 - b), screen: 1,
           glow: outCubic((t - 0.3) / 0.4) } } })
