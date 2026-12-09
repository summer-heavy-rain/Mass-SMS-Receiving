// Union OA 4-Channel 4G SMS Gateway v1.0 - Stackable 3D Printable Enclosure
// Fits 98mm x 98mm PCB with M3 holes at (5,5), (93,5), (5,93), (93,93)
// Ready for JLCPCB 3D Printing (三维猴) - LEDO 6060 Resin or PA12 Nylon

$fn = 36;

pcb_w = 98.0;
pcb_h = 98.0;
clr = 0.8;          // PCB clearance per side
wall = 2.2;         // Wall thickness
outer_w = pcb_w + 2 * (clr + wall); // 104.0mm
outer_h = pcb_h + 2 * (clr + wall); // 104.0mm
bot_h = 18.0;       // Bottom tray height
top_h = 6.0;        // Top lid height
standoff_h = 5.0;   // PCB bottom clearance

pcb_ox = clr + wall; // 3.0mm
pcb_oy = clr + wall; // 3.0mm
holes = [[5, 5], [93, 5], [5, 93], [93, 93]];

module bottom_tray() {
    difference() {
        union() {
            // Outer shell
            cube([outer_w, outer_h, bot_h]);
        }
        // Inner cavity
        translate([wall, wall, 2.0])
            cube([outer_w - 2*wall, outer_h - 2*wall, bot_h]);
        // Left wall cutouts: DC-005 (Y=20), KF301 (Y=38), USB-C (Y=74)
        translate([-1, pcb_oy + 14, 2.0 + standoff_h])
            cube([wall + 2, 12, 10]); // DC-005
        translate([-1, pcb_oy + 32, 2.0 + standoff_h])
            cube([wall + 2, 12, 10]); // KF301 12V
        translate([-1, pcb_oy + 68, 2.0 + standoff_h])
            cube([wall + 2, 12, 7]);  // USB-C
        // Top & Bottom RF antenna cable exit slots (CH1/CH2 at Y=0, CH3/CH4 at Y=outer_h)
        for (ax = [48, 80]) {
            translate([pcb_ox + ax - 5, -1, 2.0 + standoff_h + 2])
                cube([10, wall + 2, 8]);
            translate([pcb_ox + ax - 5, outer_h - wall - 1, 2.0 + standoff_h + 2])
                cube([10, wall + 2, 8]);
        }
        // Bottom ventilation slots
        for (vx = [20 : 12 : 84]) {
            translate([vx, 22, -1]) cube([5, 60, 4]);
        }
    }
    // 4x M3 PCB standoffs (6.5mm OD, 2.8mm self-tap/insert bore)
    for (p = holes) {
        translate([pcb_ox + p[0], pcb_oy + p[1], 2.0])
            difference() {
                cylinder(d = 6.5, h = standoff_h);
                translate([0, 0, -0.5]) cylinder(d = 2.8, h = standoff_h + 1);
            }
    }
}

module top_lid() {
    difference() {
        union() {
            cube([outer_w, outer_h, 2.2]);
            // Inner snap-fit lip
            translate([wall + 0.3, wall + 0.3, -3.0])
                cube([outer_w - 2*(wall + 0.3), outer_h - 2*(wall + 0.3), 3.0]);
        }
        // Hollow inner lip
        translate([wall + 2.3, wall + 2.3, -3.5])
            cube([outer_w - 2*(wall + 2.3), outer_h - 2*(wall + 2.3), 4.0]);
        // Cooling grille slots over the 4x Air780EP modules
        for (vx = [32 : 8 : 88]) {
            translate([vx, 14, -1]) cube([3.5, 76, 5]);
        }
        // 4x corner M3 screw clearance holes
        for (p = holes) {
            translate([pcb_ox + p[0], pcb_oy + p[1], -4])
                cylinder(d = 3.4, h = 8);
        }
    }
}

// Render bottom tray by default; uncomment top_lid() to export top cover
bottom_tray();
// translate([outer_w + 10, 0, 3.0]) top_lid();
