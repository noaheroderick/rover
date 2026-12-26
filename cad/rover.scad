// Pi 3 tabletop rover. Units are millimetres.
// In assembly +X is front, +Y is left. Choose "chassis" or "caster_spacer" to export.
/* [Output] */
part = "assembly"; // [assembly,chassis,caster_spacer]

/* [Dimensions] */
deck_thickness = 5;
caster_spacer_height = 23; // Change after measuring the wheels and installed axle height.
motor_center_y = 66.7;
wheel_diameter = 65;

/* [Hidden] */
$fn = 48;
epsilon = 0.02;
axle_x = 35;
axle_z = -11.22;
motor_width = 18.6;
motor_height = 22.44;
motor_x = axle_x - 53.7;
caster_x = -76;
caster_hole_pitch = 15.49;
pi_corner = [87, 68];
drive_corner = [-86, -65];
drive_mounts = [[0, 0], [43.18, 0], [43.18, 36.58], [0, 36.58]];
bank_center = [29, -26];
aa_center = [-54, 44];
motor_ties = [-13.5, -5.5];

module rounded_rectangle(size, r) {
    offset(r = r)
        square([size.x - 2*r, size.y - 2*r], center = true);
}

module round_block(size, r) {
    linear_extrude(size.z) rounded_rectangle(size, r);
}

module profile() {
    offset(r = 3) offset(delta = -3)
        polygon([
            [-97,-72], [-86,-86], [-3,-86], [3,-69], [87,-69], [97,-58],
            [97,58], [87,69], [3,69], [-3,86], [-86,86], [-97,72]
        ]);
}

module slot(at, size, radius = 1.2) {
    translate([at.x, at.y, -epsilon])
        linear_extrude(deck_thickness + 2*epsilon) rounded_rectangle(size, radius);
}

module hole(d) {
    translate([0, 0, -epsilon]) cylinder(d = d, h = deck_thickness + 2*epsilon);
}

module standoff_hole() {
    hole(2.9);
    translate([0, 0, -epsilon]) cylinder(d1 = 5.4, d2 = 2.85, h = 1.28);
}

module pi_mounts() {
    for (x = [3.5, 61.5], y = [3.5, 52.5])
        translate([pi_corner.x - x, pi_corner.y - y]) children();
}

module driver_mounts() {
    for (point = drive_mounts)
        translate(drive_corner + point) children();
}

module flip_side(side = 1) {
    if (side == 1) children();
    else mirror([0, 1, 0]) children();
}

module motor_guides() {
    // Rear rails straddle the can and gearbox. The forward inboard rails
    // leave a gap around the unused second shaft.
    inner_y = motor_center_y - motor_width/2;
    outer_y = motor_center_y + motor_width/2;
    for (side = [-1, 1]) flip_side(side) {
        translate([-19, inner_y - 3.4, -4]) cube([23, 3, 4 + epsilon]);
        translate([-19, outer_y + 0.4, -4]) cube([17, 3, 4 + epsilon]);
        translate([43, inner_y - 3.4, -4]) cube([8, 3, 4 + epsilon]);
        // Touches the square gearbox shoulder, leaving its projecting ear free.
        translate([47, inner_y - 3.4, -4]) cube([3, 11, 4 + epsilon]);
    }
}

module deck() {
    difference() {
        union() {
            linear_extrude(deck_thickness) profile();
            motor_guides();
        }
        pi_mounts() standoff_hole();
        driver_mounts() standoff_hole();
        for (y = [-caster_hole_pitch/2, caster_hole_pitch/2])
            translate([caster_x, y]) hole(2.5);
        for (side = [-1, 1]) flip_side(side)
            for (x = motor_ties) {
                for (y = [50, 81])
                    slot([x, y], [5.2, 3.4]);
                // Recess the zip ties so the power bank can sit flat.
                translate([x, 65.5, deck_thickness - 1.3])
                    round_block([4.8, 32, 1.3 + epsilon], 0.8);
            }
        // 15 mm hook-and-loop straps. The openings double as finger access.
        for (x = [15, 65], y = [-55, 3.1])
            slot([x, y], [17, 3.3]);
        for (y = [6.1, 81.4])
            slot([aa_center.x, y], [17, 3.3]);
        slot([-11, 7.2], [19, 6.5]);
        for (x = [17, 31, 45, 59], y = [31, 43, 55])
            slot([x, y], [7, 8], 2);
        for (x = [-71, -52, -33])
            slot([x, 43], [10, 25], 2.5);
        for (x = [32, 45, 58])
            slot([x, bank_center.y], [6, 31], 2.5);
        for (y = [-24, 0, 24])
            slot([88, y], [5, 12], 2);
        for (x = [37, 80])
            translate([x, 3.1]) hole(3.2);
    }
}

module caster_spacer() {
    difference() {
        round_block([27, 28, caster_spacer_height], 4);
        for (y = [-caster_hole_pitch/2, caster_hole_pitch/2])
            translate([0, y, -epsilon])
                cylinder(d = 2.5, h = caster_spacer_height + 2*epsilon);
        translate([0, 0, -epsilon])
            cylinder(d = 8, h = caster_spacer_height + 2*epsilon);
    }
}

module wheel() {
    color("#181d23") difference() {
        cylinder(d = wheel_diameter, h = 15, center = true);
        cylinder(d = wheel_diameter - 8, h = 19, center = true);
    }
    color("#e7e9e5") {
        translate([0, 0, -1.75]) cylinder(d = 12, h = 18.5, center = true);
        difference() {
            cylinder(d = wheel_diameter - 7, h = 13, center = true);
            cylinder(d = wheel_diameter - 13, h = 14, center = true);
        }
        for (angle = [0:60:300])
            rotate([0, 0, angle]) translate([8, -3, -4]) cube([20, 6, 8]);
    }
}

module motor_preview() {
    color("#efba43") translate([motor_x + 28, motor_center_y - motor_width/2, -motor_height])
        cube([37.2, motor_width, motor_height]);
    color("#a0a5a7") translate([motor_x, motor_center_y - 9, -21])
        cube([30, 18, 20]);
    color("#f7f0d7") translate([axle_x, 50, axle_z]) rotate([-90, 0, 0])
        cylinder(d = 5.4, h = 34.7);
    translate([axle_x, 87, axle_z]) rotate([-90, 0, 0]) wheel();
}

module pi_preview() {
    standoff = 8;
    color("#c9c4ac") pi_mounts()
        translate([0, 0, deck_thickness]) cylinder(d = 5, h = standoff, $fn = 6);
    translate([pi_corner.x, pi_corner.y, deck_thickness + standoff]) rotate([0, 0, 180]) {
        color("#317b55") translate([42.5, 28, 0]) round_block([85, 56, 1.6], 3);
        color("#a9b4bc") for (y = [2, 21, 40]) translate([68, y, 1.6])
            cube([18.5, 14.5, 15]);
        color("#9ba5ad") translate([2, -1, 1.6]) cube([9, 6, 3]);
        color("#a9b4bc") translate([24, -0.7, 1.6]) cube([15, 12, 5.5]);
        color("#354451") translate([32, 20, 1.6]) cube([15, 15, 2]);
        color("#272a2d") translate([4, 49, 1.6]) cube([51, 5, 2.5]);
        color("#d9ae58") for (i = [0:19], y = [50.2, 52.74])
            translate([5.2 + 2.54*i, y, 3.6]) cube([0.65, 0.65, 5]);
    }
}

module driver_preview() {
    color("#c9c4ac") driver_mounts() translate([0, 0, deck_thickness])
        cylinder(d = 5, h = 8, $fn = 6);
    translate([drive_corner.x - 2.54, drive_corner.y - 2.54, deck_thickness + 8]) {
        color("#303841") translate([24.13, 20.83, 0]) round_block([48.26, 41.66, 1.6], 2);
        color("#417d9d") for (y = [5, 16, 27])
            translate([1, y, 1.6]) cube([9, 10, 9]);
        color("#272a2d") translate([43, 13, 1.6]) cube([3, 15.24, 7]);
    }
}

module battery_preview(center, size, strap_x, body) {
    translate([center.x, center.y, deck_thickness]) {
        color(body) round_block(size, 3);
        color("#343c45") for (x = strap_x) {
            translate([x - 7.5, -size.y/2 - 0.4, 0])
                cube([15, size.y + 0.8, 0.8]);
            translate([x - 7.5, -size.y/2 - 0.4, size.z - 0.4])
                cube([15, size.y + 0.8, 1.2]);
            for (edge = [-1, 1])
                translate([x - 7.5, edge*size.y/2 - 0.4, 0.4])
                    cube([15, 0.8, size.z - 0.4]);
        }
    }
}

module assembly() {
    color("#247e90") deck();
    color("#247e90") translate([caster_x, 0, -caster_spacer_height]) caster_spacer();
    translate([caster_x, 0, -caster_spacer_height]) {
        color("#2c3136") translate([0, 0, -9]) cylinder(d = 24, h = 9);
        color("#a5afb9") translate([0, 0, -11.3]) sphere(d = 19.05);
    }
    for (side = [-1, 1]) flip_side(side) motor_preview();
    pi_preview();
    driver_preview();
    battery_preview(bank_center, [104, 52.3, 26], [-14, 36], "#c9ced0");
    battery_preview(aa_center, [70, 63.5, 19], [0], "#414951");
    color("#bfc6cd") translate([-85, 68, deck_thickness + 19]) cube([7, 5, 1.2]);
}

assert(caster_spacer_height > 8, "Caster spacer requires at least 8 mm of height.");
if (part == "chassis") {
    // Place the clean upper face on the print bed, with motor guides facing up.
    translate([0, 0, deck_thickness]) rotate([180, 0, 0]) deck();
} else if (part == "caster_spacer") {
    caster_spacer();
} else if (part == "assembly") {
    assembly();
} else {
    assert(false, "Choose assembly, chassis or caster_spacer.");
}
