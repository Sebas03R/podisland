.pragma library
// Clip timelines for the AirPods card (60 fps). Each returns the pose for a
// frame: open (lid 0..1), left/right (bud out 0..1), spin (yaw degrees).
var FPS = 60
function ease(t) { t = Math.max(0, Math.min(1, t)); return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2 }
function seg(t, a, b) { return ease((t - a) / (b - a)) }
var BASE = 4, SWAY = 5, LOOP = 6.0

var clips = []
// intro: closed case turns in and opens (buds stay in the case)
clips.push({ key: "intro", dur: 1.6, pose: function(t) {
  return { open: seg(t, 0.1, 0.95), left: 0, right: 0, spin: -32 + (BASE + 32) * seg(t, 0, 1.6) } } })
// idle loops at each open state (sway is a full sine, starts/ends at BASE)
var states = { "in": [0, 0], "L": [1, 0], "R": [0, 1], "LR": [1, 1] }
for (var k in states) (function(k, lr) {
  clips.push({ key: "idle-" + k, dur: LOOP, pose: function(t) {
    return { open: 1, left: lr[0], right: lr[1], spin: BASE + SWAY * Math.sin(2 * Math.PI * t / LOOP) } } })
})(k, states[k])
// bud transitions between open states (0.9 s)
function trans(key, from, to) {
  clips.push({ key: key, dur: 0.9, pose: function(t) {
    var e = seg(t, 0, 0.9)
    return { open: 1, left: from[0] + (to[0] - from[0]) * e, right: from[1] + (to[1] - from[1]) * e, spin: BASE } } })
}
var names = ["in", "L", "R", "LR"]
for (var i = 0; i < names.length; i++) for (var j = 0; j < names.length; j++) if (i !== j)
  trans(names[i] + "-to-" + names[j], states[names[i]], states[names[j]])
// close from each open state: buds sink, then the lid shuts while the case turns away
for (var c = 0; c < names.length; c++) (function(n, lr) {
  var hasBuds = lr[0] + lr[1] > 0
  var lidStart = hasBuds ? 0.55 : 0.0
  clips.push({ key: "close-" + n, dur: lidStart + 0.95, pose: function(t) {
    var b = 1 - seg(t, 0, 0.8)
    return { open: 1 - seg(t, lidStart, lidStart + 0.85), left: lr[0] * b, right: lr[1] * b,
             spin: BASE + (-10 - BASE) * seg(t, 0, lidStart + 0.95) } } })
})(names[c], states[names[c]])
