// =========================================================
// CO-PRO LIGHT - PLA Enclosure v9 (Parametric OpenSCAD)
// Base: v8 + bottom screw pad reinforcement on main shell
//   - pads start at z = 2.0mm (solidly fused into the 2.65mm rear floor)
//   - <43 deg overhang ramp recalculated for actual protrusion (2.85mm)
// Optimized for SUPPORT-FREE 3D printing (Bambu Lab A1 Mini)
// =========================================================

// --- VIEW / EXPORT MODE ---
// "assembled"    : full assembly with internal ghost components
// "section"      : center cutaway for clearance inspection
// "print_shell"  : main shell face-down on build plate (STL ready)
// "print_lid"    : L-shaped rear lid lying on its side (STL ready)
// "test_bezel"   : 3mm display bezel test jig with 45 deg chamfer & standoffs
// "test_button"  : 34x34mm side-printed button pocket test (~8 min, use brim)
mode = "print_shell";
show_internals = true;   // active only in assembled/section modes

$fn = 48;

// --- EXTERNAL ENCLOSURE DIMENSIONS (mm) ---
base_len    = 140;   // base depth
case_w      = 110;   // total width
front_len   = 116;   // front face diagonal length
front_ang   = 71;    // front face tilt angle from base (degrees)
top_thick   = 17;    // top ridge thickness (plenty of clearance for JST connector)
back_drop   = 70;    // rear vertical recess drop
back_tilt   = 4;     // slight tilt on rear vertical wall (degrees)
rear_tip_h  = 20;    // tail edge height (clearance above USB-C plug)

wall        = 3.0;   // wall thickness
tol         = 0.35;  // lid fit clearance (use 0.40 for a looser fit)
r_out       = 3.5;   // outer profile corner radius
r_in        = 5.0;   // inner L-bend fillet radius
side_bevel  = 2.4;   // 45 deg chamfer on left/right outer edges

// --- WEACT 4.2" E-PAPER DISPLAY (from datasheet) ---
pcb_w       = 91.80;
pcb_h       = 89.80;
hole_dx     = 86.20; // horizontal mounting hole spacing (91.8 - 2x2.8)
hole_dy     = 84.20; // vertical mounting hole spacing   (89.8 - 2x2.8)
glass_thick = 1.2;   // glass + adhesive thickness in front of PCB (verify with calipers)
glass_gap   = 0.2;   // clearance between glass and front wall (0 = glass flush)
pcb_front_z = wall + glass_gap + glass_thick; // Z position of front PCB face

// --- DISPLAY WINDOW (ANTI-PARALLAX WITH 45 DEG CHAMFER) ---
// E-paper active area: 84.8 x 63.6 mm
win_w        = 86.4; // inner opening flush with glass (+0.8mm/side)
win_h        = 64.2; // inner opening flush with glass (+0.3mm/side)
win_r        = 2.5;  // inner corner radius (zero corner pixel clipping)
win_chamfer  = 1.8;  // 45 deg outward chamfer (visual outer radius = 4.3mm)
win_bottom   = 35.0; // distance from base to bottom edge of inner window
win_offset_y = 2.6;  // compensates for the wider bottom white bezel on the panel

win_center_diag = win_bottom + win_h/2;
pcb_center_diag = win_center_diag - win_offset_y;
pcb_shift_y     = pcb_center_diag - front_len/2;

// --- 400-POINT BREADBOARD + ESP32 (LENGTHWISE) ---
bb_len_x    = 83.0;  // breadboard length along X (82mm + clearance)
bb_w_y      = 56.0;  // breadboard width along Y  (55mm + clearance)
bb_x0       = 15.0;  // breadboard tray start distance from front edge

// --- 12x12mm TACTILE BUTTON (INSERTED FROM OUTSIDE, SOLDERED INSIDE) ---
btn_body     = 12.4;  // square pocket (12mm body + 0.4mm clearance)
btn_body_h   = 4.3;   // body height WITHOUT cap (verify with calipers)
btn_recess   = 0.5;   // body sits 0.5mm below outer rear surface
btn_ledge    = 1.6;   // support ledge thickness behind button body
btn_win_x    = 14.0;  // lead pass-through slot along X (12.5mm pin pitch)
btn_win_y    = 7.6;   // lead pass-through slot along Y (5.0mm pin pitch)
btn_wall     = 3.0;   // boss wall thickness around pocket
btn_offset_z = -10.0; // vertical offset on 70mm rear wall (well below JST)
btn_pocket_d = btn_recess + btn_body_h;  // pocket depth from outer face
btn_back_z   = btn_pocket_d + btn_ledge; // inner boss depth

// --- REAR USB CABLE SLOT (45 DEG TRAPEZOID, SUPPORT-FREE) ---
usb_top_w   = 7.0;   // top width (flares out at 45 deg toward the bottom)
usb_h       = 9.0;   // usable height from rear floor

// --- FASTENERS (DISPLAY + BOTTOM-MOUNTED LID SCREWS) ---
// Use M3x10 or M3x12 screws (socket, button, or pan head: fully recessed)
m25_pilot       = 2.2;  // M2.5 self-tapping pilot hole (display)
lid_screw_d     = 3.4;  // M3 clearance hole through shell base
lid_screw_pilot = 2.7;  // M3 self-tapping pilot hole in rear lid bosses
lid_screw_x     = base_len - 9.5; // 130.5mm (close to rear wall)
lid_screw_y     = 33.0; // clears both side ledges and USB cable slot
shell_pad_z     = 5.5;  // top Z height of internal screw pad on shell floor
shell_cbore_d   = 6.4;  // M3 screw head counterbore diameter from underneath
shell_cbore_h   = 3.2;  // counterbore depth (leaves 2.3mm solid PLA seat)

// =========================================================
// 2D PROFILE VERTICES (X-Z Plane)
// =========================================================
inner_w = case_w - 2*wall;

P0 = [0, 0];
P1 = [front_len * cos(front_ang), front_len * sin(front_ang)];
P2 = [P1[0] + top_thick, P1[1] - 0.8];
P3 = [P2[0] + back_drop * sin(back_tilt), P2[1] - back_drop * cos(back_tilt)];
P4 = [base_len, rear_tip_h];
P5 = [base_len, 0];

M_back = [(P2[0] + P3[0])/2, (P2[1] + P3[1])/2];
tail_z_at_screw = P4[1] + (P3[1] - P4[1]) * ((P4[0] - lid_screw_x) / (P4[0] - P3[0]));

// =========================================================
// 2D HELPER MODULES & COORDINATE TRANSFORMS
// =========================================================
module rounded_rect_2d(w, h, r) {
    offset(r = r)
        square([w - 2*r, h - 2*r], center = true);
}

// Subtractive display window volume: 45 deg chamfer on Z=0..win_chamfer, straight through wall
module display_window_cutout() {
    translate([0, 0, win_chamfer - 0.1])
        linear_extrude(height = wall - win_chamfer + 2.5)
            rounded_rect_2d(win_w, win_h, win_r);
    hull() {
        translate([0, 0, -0.4])
            linear_extrude(height = 0.02)
                offset(r = win_chamfer + 0.4)
                    rounded_rect_2d(win_w, win_h, win_r);
        translate([0, 0, win_chamfer])
            linear_extrude(height = 0.02)
                rounded_rect_2d(win_w, win_h, win_r);
    }
}

module profile_raw_2d() {
    polygon(points = [P0, P1, P2, P3, P4, P5]);
}

module outer_profile_2d() {
    offset(r = r_out)
        offset(r = -r_out)
            offset(r = -r_in)
                offset(r = r_in)
                    profile_raw_2d();
}

module inner_profile_2d() {
    offset(r = -wall) outer_profile_2d();
}

module hollow_ring_2d() {
    difference() {
        outer_profile_2d();
        inner_profile_2d();
    }
}

module rear_cut_mask_2d() {
    polygon(points = [
        [P2[0] - 1.0,  P2[1] + 15],
        [P2[0] - 4.5,  P2[1] - 6.0],
        [P3[0] - 10.0, P3[1] - 10.0],
        [P4[0] - 20.0, wall],
        [P4[0] + 15.0, wall],
        [P4[0] + 15.0, P2[1] + 15]
    ]);
}

module extrude_beveled_y(w, b = 2.4, steps = 6) {
    rotate([90, 0, 0])
        linear_extrude(height = w - 2*b, center = true)
            children();
    dh = b / steps;
    for (side = [-1, 1]) {
        for (i = [0 : steps - 1]) {
            inset = (i + 0.5) * dh;
            y_pos = side * ((w/2 - b) + (i + 0.5) * dh);
            translate([0, y_pos, 0])
                rotate([90, 0, 0])
                    linear_extrude(height = dh + 0.02, center = true)
                        offset(delta = -inset)
                            children();
        }
    }
}

// Local frame on the front face (Z+ = inward, Y+ = upward along diagonal)
module on_front_face() {
    translate([(front_len/2) * cos(front_ang), 0, (front_len/2) * sin(front_ang)])
        rotate([0, 180 - front_ang, 0])
            rotate([0, 0, 90])
                children();
}

// Local frame on the 70mm rear wall (Z+ = inward, X+ = upward, Y+ = build-plate side)
module on_back_wall() {
    translate([M_back[0] - btn_offset_z * sin(back_tilt), 0, M_back[1] + btn_offset_z * cos(back_tilt)])
        rotate([0, -(90 + back_tilt), 0])
            children();
}

// Internal button boss (shared by rear_lid and test_button)
module button_pocket_add() {
    boss     = btn_body + 2*btn_wall;
    ramp_len = btn_back_z - wall;

    translate([0, 0, (wall - 0.6 + btn_back_z)/2])
        cube([boss, boss, btn_back_z - (wall - 0.6)], center = true);

    // 45 deg print-safe ramp on +Y side (build-plate side in print_lid mode)
    hull() {
        translate([0, boss/2 - 0.1, (wall + btn_back_z)/2])
            cube([boss, 0.2, ramp_len], center = true);
        translate([0, boss/2 + ramp_len, wall - 0.3])
            cube([boss, 0.2, 0.6], center = true);
    }
}

// Button pocket cutout: open to outside (Z-), through-slot for leads
module button_pocket_sub() {
    translate([0, 0, (btn_pocket_d - 2)/2])
        cube([btn_body, btn_body, btn_pocket_d + 2], center = true);

    translate([0, 0, (btn_back_z)/2])
        cube([btn_win_x, btn_win_y, btn_back_z + 4], center = true);
}

// =========================================================
// PART 1: MAIN SHELL (RECESSED BOTTOM M3 SCREWS)
// =========================================================
module main_shell() {
    // Past x=120, the tolerance cutout lowers the floor to (wall - tol) = 2.65mm:
    // pads start at z=2.0mm to fuse solidly into the floor.
    floor_rear_z   = wall - tol;                 // 2.65mm
    pad_z0         = floor_rear_z - 0.65;        // 2.00mm (embedded in floor)
    pad_protrusion = shell_pad_z - floor_rear_z; // 2.85mm above rear floor

    difference() {
        union() {
            // Hollowed outer shell with rear opening
            difference() {
                extrude_beveled_y(case_w, side_bevel) outer_profile_2d();

                rotate([90, 0, 0])
                    linear_extrude(height = inner_w, center = true)
                        inner_profile_2d();

                rotate([90, 0, 0])
                    linear_extrude(height = inner_w, center = true)
                        offset(delta = tol) rear_cut_mask_2d();
            }

            // Internal side ledges to support the rear lid
            for (side = [-1, 1]) {
                ledge_w = 2.2;
                translate([0, side * (inner_w/2 - ledge_w/2), 0])
                    rotate([90, 0, 0])
                        linear_extrude(height = ledge_w, center = true)
                            intersection() {
                                difference() {
                                    offset(r = -wall) outer_profile_2d();
                                    offset(r = -(wall + 2.6)) outer_profile_2d();
                                }
                                offset(delta = -2.0) rear_cut_mask_2d();
                            }
            }

            // WeAct 4.2" display standoffs and alignment rails
            on_front_face() {
                for (sx = [-1, 1], sy = [-1, 1]) {
                    translate([sx * hole_dx/2, sy * hole_dy/2 + pcb_shift_y, wall - 0.2])
                        cylinder(d = 5.6, h = glass_thick + glass_gap + 0.2);
                }
                rail_top_z = pcb_front_z + 1.3;
                for (sx = [-1, 1]) {
                    translate([sx * (pcb_w/2 + 1.3), pcb_shift_y, (wall + rail_top_z)/2 - 0.1])
                        cube([2.0, 22, rail_top_z - wall + 0.2], center = true);
                }
                for (sy = [-1, 1]) {
                    translate([0, sy * (pcb_h/2 + 1.3) + pcb_shift_y, (wall + rail_top_z)/2 - 0.1])
                        cube([22, 2.0, rail_top_z - wall + 0.2], center = true);
                }
            }

            // Low-profile floor tray for 400pt breadboard LENGTHWISE (83 x 56 mm)
            rail_h = 2.5;
            for (sy = [-1, 1]) {
                translate([bb_x0 + bb_len_x/2, sy * (bb_w_y/2 + 1.0), wall + rail_h/2 - 0.1])
                    cube([bb_len_x + 4, 2.0, rail_h], center = true);
            }
            hull() {
                translate([bb_x0 - 1.0, 0, wall + rail_h/2 - 0.1])
                    cube([2.0, bb_w_y + 4, rail_h], center = true);
                translate([bb_x0 - 1.0 - rail_h * 2.0, 0, wall])
                    cube([0.4, bb_w_y + 4, 0.2], center = true);
            }
            translate([bb_x0 + bb_len_x + 1.0, 0, wall + rail_h/2 - 0.1])
                cube([2.0, bb_w_y + 4, rail_h], center = true);

            // 2 low internal floor pads for bottom M3 screws (fused into floor + <43 deg ramp)
            for (sy = [-1, 1]) {
                hull() {
                    translate([lid_screw_x, sy * lid_screw_y, pad_z0])
                        cylinder(d = 9.6, h = shell_pad_z - pad_z0);
                    translate([lid_screw_x - pad_protrusion * 2.1, sy * lid_screw_y, pad_z0])
                        cylinder(d = 9.6, h = floor_rear_z - pad_z0 + 0.1);
                }
            }
        }

        // --- MAIN SHELL CUTOUTS ---
        on_front_face() {
            translate([0, pcb_shift_y + win_offset_y, 0])
                display_window_cutout();

            for (sx = [-1, 1], sy = [-1, 1]) {
                translate([sx * hole_dx/2, sy * hole_dy/2 + pcb_shift_y, 1.2])
                    cylinder(d = m25_pilot, h = wall + glass_thick + glass_gap + 2);
            }
        }

        // 2 bottom M3 through-holes + recessed counterbores (Z=0)
        for (sy = [-1, 1]) {
            translate([lid_screw_x, sy * lid_screw_y, -0.5])
                cylinder(d = shell_cbore_d, h = shell_cbore_h + 0.5);
            translate([lid_screw_x, sy * lid_screw_y, -0.5])
                cylinder(d = lid_screw_d, h = shell_pad_z + 2.0);
        }
    }
}

// =========================================================
// PART 2: L-SHAPED REAR LID (CLEAN EXTERIOR + INTERNAL BOSSES)
// =========================================================
module rear_lid() {
    cov_w      = inner_w - 2*tol;
    boss_d     = 9.6;
    boss_x0    = lid_screw_x - boss_d/2;
    boss_x1    = base_len - wall + 0.5;   // fused into rear tail wall
    boss_len_x = boss_x1 - boss_x0;
    boss_bot_z = shell_pad_z + 0.2;       // 0.2mm clearance above shell floor pad
    boss_top_z = tail_z_at_screw + 2.0;   // trimmed cleanly by outer_profile_2d
    boss_h     = boss_top_z - boss_bot_z;
    ramp_dy    = (base_len - wall) - boss_x0; // exact 45 deg ramp toward build plate (+Y)

    difference() {
        union() {
            // L-shaped shell (completely smooth outer tail surface)
            rotate([90, 0, 0])
                linear_extrude(height = cov_w, center = true)
                    intersection() {
                        hollow_ring_2d();
                        rear_cut_mask_2d();
                    }

            // Top retention tab hooking under the upper ridge
            translate([P2[0] - 4.2, 0, P2[1] - wall - 1.3])
                cube([7.5, cov_w - 14, 2.2], center = true);

            // 12x12mm tactile button boss
            on_back_wall() button_pocket_add();

            // 2 internal M3 threaded bosses fused into rear wall + 45 deg print-safe ramps
            intersection() {
                rotate([90, 0, 0])
                    linear_extrude(height = cov_w, center = true)
                        outer_profile_2d();

                for (sy = [-1, 1]) {
                    translate([(boss_x0 + boss_x1)/2, sy * lid_screw_y, (boss_bot_z + boss_top_z)/2])
                        cube([boss_len_x, boss_d, boss_h], center = true);
                    hull() {
                        translate([(boss_x0 + boss_x1)/2, sy * lid_screw_y + boss_d/2 - 0.1, (boss_bot_z + boss_top_z)/2])
                            cube([boss_len_x, 0.2, boss_h], center = true);
                        translate([boss_x1, sy * lid_screw_y + boss_d/2 - 0.1 + ramp_dy, (boss_bot_z + boss_top_z)/2])
                            cube([1.0, 0.2, boss_h], center = true);
                    }
                }
            }
        }

        // --- REAR LID CUTOUTS ---
        on_back_wall() button_pocket_sub();

        // 45 deg trapezoid USB cable slot (prints cleanly on its side without supports)
        translate([base_len - 2, 0, 0])
            rotate([90, 0, 90])
                linear_extrude(height = 14, center = true)
                    polygon(points = [
                        [-usb_top_w/2,                  wall + usb_h],
                        [ usb_top_w/2,                  wall + usb_h],
                        [ usb_top_w/2 + usb_h + 1.0,    wall - 1.0],
                        [-(usb_top_w/2 + usb_h + 1.0),  wall - 1.0]
                    ]);

        // 2 blind M3 pilot holes from underneath (stop 4mm below outer top surface)
        for (sy = [-1, 1]) {
            translate([lid_screw_x, sy * lid_screw_y, boss_bot_z - 1.0])
                cylinder(d = lid_screw_pilot, h = (tail_z_at_screw - 4.0) - (boss_bot_z - 1.0));
        }
    }
}

// =========================================================
// TEST JIG 1: DISPLAY BEZEL FIT TEST (3mm + 45 DEG CHAMFER)
// =========================================================
module test_bezel() {
    rail_top_z = pcb_front_z + 1.3;
    difference() {
        union() {
            linear_extrude(height = wall)
                rounded_rect_2d(104, 102, 5);
            for (sx = [-1, 1], sy = [-1, 1]) {
                translate([sx * hole_dx/2, sy * hole_dy/2, wall - 0.2])
                    cylinder(d = 5.6, h = glass_thick + glass_gap + 0.2);
            }
            for (sx = [-1, 1])
                translate([sx * (pcb_w/2 + 1.3), 0, (wall + rail_top_z)/2 - 0.1])
                    cube([2.0, 20, rail_top_z - wall + 0.2], center = true);
            for (sy = [-1, 1])
                translate([0, sy * (pcb_h/2 + 1.3), (wall + rail_top_z)/2 - 0.1])
                    cube([20, 2.0, rail_top_z - wall + 0.2], center = true);
        }
        translate([0, win_offset_y, 0])
            display_window_cutout();
        for (sx = [-1, 1], sy = [-1, 1]) {
            translate([sx * hole_dx/2, sy * hole_dy/2, 1.2])
                cylinder(d = m25_pilot, h = wall + glass_thick + glass_gap + 2);
        }
    }
}

// =========================================================
// TEST JIG 2: SIDE-PRINTED BUTTON POCKET TEST (~8 MIN)
// =========================================================
module test_button() {
    // Same build-plate orientation as rear_lid: +Y side on Z=0 (rotate -90)
    translate([0, 0, 17])
        rotate([-90, 0, 0])
            difference() {
                union() {
                    translate([0, 0, wall/2])
                        cube([34, 34, wall], center = true);
                    button_pocket_add();
                }
                button_pocket_sub();
            }
}

// =========================================================
// GHOST INTERNALS (clearance & collision preview)
// =========================================================
module ghost_internals() {
    // 1. WeAct 4.2" display + active area (cyan) + JST connector (red)
    on_front_face() {
        %color("white", 0.5)
            translate([0, pcb_shift_y, wall + glass_gap + glass_thick/2])
                cube([90.1, 77.0, glass_thick], center = true);
        %color("cyan", 0.4)
            translate([0, pcb_shift_y + win_offset_y, wall + glass_gap + 0.2])
                cube([84.8, 63.6, 0.4], center = true);
        %color("darkgreen", 0.5)
            translate([0, pcb_shift_y, pcb_front_z + 0.8])
                cube([pcb_w, pcb_h, 1.6], center = true);
        %color("red", 0.4)
            translate([0, pcb_shift_y + 23, pcb_front_z + 1.6 + 4.5])
                cube([26, 16, 9], center = true);
    }

    // 2. 400pt breadboard LENGTHWISE (82 x 55 mm) + ESP32 + USB-C plug
    %color("lightblue", 0.6)
        translate([bb_x0 + 82/2, 0, wall + 8.5/2])
            cube([82, 55, 8.5], center = true);
    %color("navy", 0.55)
        translate([bb_x0 + 42, 0, wall + 8.5 + 10/2])
            cube([52, 28, 10], center = true);
    %color("gray", 0.55)
        translate([bb_x0 + 42 + 26 + 14, 0, wall + 8.5 + 6])
            cube([28, 12, 8], center = true);

    // 3. 12x12mm tactile switch in pocket + leads + round cap
    on_back_wall() {
        %color("black", 0.7)
            translate([0, 0, btn_recess + btn_body_h/2])
                cube([12, 12, btn_body_h], center = true);
        for (sx = [-1, 1], sy = [-1, 1])
            %color("silver", 0.9)
                translate([sx * 6.25, sy * 2.5, btn_pocket_d + 1.75])
                    cube([0.6, 1.0, 3.5], center = true);
        %color("deepskyblue", 0.8)
            translate([0, 0, -6.3])
                cylinder(d = 11.0, h = 6.0);
    }
}

// =========================================================
// RENDER BASED ON SELECTED MODE
// =========================================================
if (mode == "assembled") {
    color("mediumpurple") main_shell();
    color("thistle")      rear_lid();
    if (show_internals)   ghost_internals();
}
else if (mode == "section") {
    difference() {
        union() {
            color("mediumpurple") main_shell();
            color("thistle")      rear_lid();
        }
        translate([-20, 0, -20]) cube([200, 100, 160]);
    }
    if (show_internals) ghost_internals();
}
else if (mode == "print_shell") {
    translate([front_len/2, 0, 0])
        rotate([0, -(180 - front_ang), 0])
            main_shell();
}
else if (mode == "print_lid") {
    translate([-P2[0], 0, (inner_w - 2*tol)/2])
        rotate([-90, 0, 0])
            rear_lid();
}
else if (mode == "test_bezel") {
    test_bezel();
}
else if (mode == "test_button") {
    test_button();
}