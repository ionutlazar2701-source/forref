# Training path

Training measurements are not Match Memory and not match telemetry. The watch reads them only while a training session is open. A missing sensor, a denied permission, or a rejected fix stays unavailable. No value is invented.

## What is stored

Heart rate is a live sample from 30 to 230 bpm. The result keeps the sample count, the sum, and the maximum. The phone shows the maximum and the average. The last-known reading from before the session is not used.

Distance and top speed come from accepted GPS segments only:

- a segment shorter than 4 m does not count
- a segment faster than 12 m/s does not count
- an isolated jump faster than 6 m/s does not count
- a gap longer than 15 s does not add the metres across the gap
- a pause does not add the metres walked while the timer is paused

Top speed is the fastest accepted segment, shown in km/h.

The path is the same accepted fixes, in order. Each point is the elapsed time and the latitude and longitude, rounded to about one metre. A pause, a gap, or a rejected spike inserts a break. The next point starts a new segment. Breaks are stored as an empty slot so a later drawing does not connect them with a straight line.

The path is a separate watch file, `forref_training_track.<executionId>.json`, because the execution file stays small. Synchronization sends the points with the result. After the phone confirms that result, the watch deletes the execution and the path together. The phone keeps both.

The stored path stops at 1200 accepted points. Distance and top speed continue after that, and the result is marked partial. A 1200-point path is about 4.8 km at the 4 m step. A 30-minute session at one fix per second would be too large for the watch file, so the path is the accepted movement, not every raw fix.

Indoor training, or a watch with no GPS fix, can still store heart rate. Distance, top speed, and the path stay unavailable.

## Heat map

The points are the exact accepted track. They are enough for either of these pictures on the phone, after synchronization:

- a route line, with a gap wherever the path has a break
- a density heat map, by counting time spent in each cell of a local grid

`toLocalMeters` in the sensor lab projects a point into metres from the first fix. That is the grid a heat map would use. The watch screen is 390 by 450 and is the wrong place for either picture. The watch shows the three numbers.

No picture is drawn yet. The visual is an open design choice: route line or density, and the colours. Drawing one now would invent that design.

These points are not a medical reading and not a certified distance.
