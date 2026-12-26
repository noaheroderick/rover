# Pi 3 Rover

A 3D-printable, Wi-Fi-controlled rover for smooth indoor floors. Two geared motors steer the rover and a rear ball caster supports the chassis. The open deck fits a bare Raspberry Pi 3 Model B or B+, a Cytron MDD3A, a USB power bank, and a switched AA holder.

![OpenSCAD assembly preview](Assembly.png)

## Files

| File | Use |
| --- | --- |
| [rover.scad](cad/rover.scad) | Editable OpenSCAD model. Select `assembly`, `chassis`, or `caster_spacer` in Customizer. |
| [chassis.stl](cad/chassis.stl) | Print one. Footprint 194 × 172 mm, 9 mm high including the underside motor guides. |
| [caster_spacer.stl](cad/caster_spacer.stl) | Print one. 27 × 28 × 23 mm. |
| [Underside view](Underside.png) | Shows the two mirrored motor trays and caster location. |
| [Parts and prices](Parts.md) | Exact components, hardware counts, reference dimensions, and US prices. |
| [Control software](control/rover.py) | Python driver and web server. Copy the entire `control` folder to the Pi. |

## Print

Import both STL files in millimeters. Print each in its supplied orientation. The chassis has its deck face on the build plate and its motor guides facing up. Use a build plate with at least 200 × 200 mm of usable space. Print the spacer separately if the plate is tight.

Start with PETG, a 0.4 mm nozzle, 0.20 mm layers, four walls, five top and bottom layers, and 25% infill. The test slice used about **122 g of PETG** for both pieces with supports off. A 2 mm brim fits the chassis on a full 200 mm bed if your printer needs one. Use the filament maker’s temperature settings. After printing, clear stray plastic from the screw holes and strap slots.

In OpenSCAD, select your part, render with **F6**, and use **File → Export → Export as STL** to export an edited model. The two STL files already include the print orientation.

## Assemble

1. **Identify the front.** The three slots along the rounded nose mark the front. The caster mounts underneath the rear center. Left and right are from the rover’s point of view, facing forward.
2. **Install the board standoffs first.** Fit eight female-to-female M2.5 × 8 mm standoffs with M2.5 × 8 mm countersunk screws from underneath. Check that every screw head seats flush, especially the head above the left motor. Attach both boards using M2.5 × 5 mm screws. Put the Pi’s GPIO header toward the center, the micro-USB power connector toward the left edge, and the USB/Ethernet ports facing rear. Put the MDD3A screw terminals toward the rear.
3. **Seat the two motors underneath.** Face both wire ends toward the rear. The D shafts face the sides. Run two 3.6 mm zip ties around each motor and through the corresponding pair of slots. Seat the ties in the recessed tracks on top of the deck and put the tie heads underneath. Tighten the ties until the motors cannot rock or slide. Keep the unused inner shafts free. Press the wheels onto the outer shafts, supporting the gearbox as you push. Spin them by hand and check for clearance.
4. **Fit the rear caster.** Remove the ball from the Pololu housing and use two M2 × 35 mm screws, heads inside the housing, through the bare housing, printed spacer, and deck. Put washers and locknuts on top of the deck. Refit the ball and confirm that it rolls freely. The model targets about 44 mm from the deck underside to the floor. If it rocks on a flat surface, measure from the underside to the floor with the two wheels level, then subtract the bare caster’s measured height to set `caster_spacer_height` in OpenSCAD.
5. **Strap down the power sources.** Place the AA holder behind the Pi with its lid and switch facing up. Use one 15 mm strap. Put the power bank on the front-right side with its ports toward the nose. Use two 15 mm straps. Keep the power bank button, ports, and AA switch accessible.
6. **Route the wires.** Bring the motor leads up through the center cable opening. Secure the wires and USB cable to the deck with slack at connectors and clearance from all wheels and shafts.

## Wire

Keep the power bank unplugged and the AA holder switched off with its cells removed while wiring. Use the printed labels on the MDD3A to distinguish its input header from its screw terminals.

| From | To |
| --- | --- |
| Pi BCM GPIO17, physical pin **11** | MDD3A logic header **M1A** |
| Pi BCM GPIO27, physical pin **13** | MDD3A logic header **M1B** |
| Pi BCM GPIO22, physical pin **15** | MDD3A logic header **M2A** |
| Pi BCM GPIO23, physical pin **16** | MDD3A logic header **M2B** |
| Pi ground, physical pin **14** | MDD3A logic header **GND** |
| Left motor leads | MDD3A motor output screw terminals **M1A / M1B** |
| Right motor leads | MDD3A motor output screw terminals **M2A / M2B** |
| AA holder red lead through a 3 A inline fuse | MDD3A power screw terminal **VB+** |
| AA holder black lead | MDD3A power screw terminal **VB−** |
| Power bank USB-C output via the short power cable | Pi micro-USB power port |

Leave the driver’s **5VO** header pin empty. The Pi has its own power bank and shares the driver’s ground. Use four matching AA NiMH cells in the motor holder and charge them in their matching charger. Cut the AA holder’s jumper ends off before stripping the leads for the fuse connection and terminals. Fit the fuse close to the holder, use insulated connections sized for the actual wire, and tug each connection gently to check it. Ask an adult for help with the wire stripper if needed. [Cytron MDD3A datasheet](https://cdn.robotshop.com/media/c/cyt/rb-cyt-260/pdf/cytron-3a-4-16v-dual-channel-dc-motor-driver-datasheet.pdf) · [AA holder specifications](https://www.adafruit.com/product/830) · [Raspberry Pi 3 B+ power specification](https://pip-assets.raspberrypi.com/categories/532-raspberry-pi-3-model-b/documents/RP-008338-DS-2-raspberry-pi-3-b-plus-product-brief.pdf)

## Install and drive

1. Use Raspberry Pi Imager to write **Raspberry Pi OS Lite (32-bit)** to a microSD card. Set a hostname such as `rover`, create your user, configure Wi-Fi, and enable SSH. The commands below assume both the hostname and username are `rover`. Substitute your settings as needed. Put the Pi and Mac on the same Wi-Fi network. [Raspberry Pi Imager setup](https://www.raspberrypi.com/documentation/computers/imager.html)
2. With the motors switched off, boot the Pi from its power bank. Run the following from the project folder on your Mac.

   ```sh
   scp -r control rover@rover.local:~/
   ssh -t rover@rover.local 'sudo apt update && sudo apt install -y python3-gpiozero python3-lgpio'
   ```

3. Start the controller from your Mac. Keep this terminal open while driving. Open [http://127.0.0.1:8765](http://127.0.0.1:8765) in your Mac browser and click **Connect**. The SSH tunnel carries commands over Wi-Fi. [Raspberry Pi remote access](https://www.raspberrypi.com/documentation/computers/remote-access.html)

   ```sh
   ssh -t -o ExitOnForwardFailure=yes -L 127.0.0.1:8765:127.0.0.1:8765 rover@rover.local 'python3 ~/control/rover.py'
   ```

4. Raise both drive wheels on a stable block before switching on the AA pack. Start at about 35–40% and briefly hold **W** or **↑**. Both wheels should turn as they would to move the rover forward. If one runs backward, switch the AA pack off and restart with `--invert-left` or `--invert-right` appended after `rover.py` inside the quoted command. Use both options if necessary. Click **Connect** again.
5. On a level floor, hold **WASD**, the arrow keys, or a button in the direction pad. Release to stop. **Space**, **Esc**, and **Stop** also stop the motors. If drive commands stop arriving while in motion, the Pi watchdog cuts the motor commands after about 0.45 seconds. Switch the AA holder off at the end of a drive. Shut down the Pi before unplugging its power bank.

### Simulate on the Mac

With Python 3 installed, run this from the project folder and open the same [local controller URL](http://127.0.0.1:8765). The terminal prints signed motor outputs. Use **Ctrl+C** to exit.

```sh
python3 control/rover.py --dry-run
```

## Verification

The STL exports were rendered in OpenSCAD, verified as single watertight meshes, and test-sliced in OrcaSlicer on a 200 × 200 mm plate with supports off. The controller passed simulated tests for keyboard and pointer input, stop on release, connection timeout, and shutdown. The physical assembly, battery runtime, and GPIO behavior on an actual Pi require bench verification. Check wheel clearance and direction with the wheels raised before the first floor test.
