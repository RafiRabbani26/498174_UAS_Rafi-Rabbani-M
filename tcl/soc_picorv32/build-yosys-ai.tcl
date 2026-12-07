# build-yosys.tcl
#
# Jalankan dari direktori project atau direktori mana pun:
#   tclsh build-yosys.tcl
#
# Prasyarat:
#   - tclsh
#   - sv2v (untuk mengubah SystemVerilog interface/modport menjadi Verilog)
#   - yosys
#
# Top module : top_soc_picorv32
# Output     : build_yosys/top_soc_picorv32_synth.v
#              build_yosys/top_soc_picorv32.json
#              build_yosys/yosys.log

proc require_tool {tool} {
    if {[auto_execok $tool] eq ""} {
        error "Tool '$tool' tidak ditemukan di PATH. Pastikan sudah ter-install."
    }
}

proc run_checked {cmd description} {
    puts "\n=== $description ==="
    puts "Command: [join $cmd { }]"
    if {[catch {exec {*}$cmd 2>@1} result]} {
        puts stderr $result
        error "$description gagal."
    }
    puts $result
}

# Lokasi project diambil dari lokasi file TCL, bukan current working directory.
set script_dir [file dirname [file normalize [info script]]]
set build_dir  [file join $script_dir build_yosys]
file mkdir $build_dir
cd $script_dir

require_tool sv2v
require_tool yosys

# File SystemVerilog. Interface harus disertakan dalam konversi bersama
# dengan seluruh modul yang menggunakan interface tersebut.
# top_soc_picorv32.sv pada upload memiliki trailing comma setelah .m3().
# Buat salinan build yang menghapus koma terakhir sebelum penutup port list.
set top_original [file join $script_dir top_soc_picorv32.sv]
set top_build    [file join $build_dir top_soc_picorv32_build.sv]
set fh [open $top_original r]
set top_text [read $fh]
close $fh
set top_text [string map [list ",\n    );" "\n    );"] $top_text]
set fh [open $top_build w]
puts -nonewline $fh $top_text
close $fh

set sv_files [list \
    [file join $script_dir {if_axi4_lite.sv}] \
    [file join $script_dir picorv32_axi_wrapper.sv] \
    [file join $script_dir axi4_lite_interconnect_m1s4_wrapper.sv] \
    [file join $script_dir axi4_lite_gpio_wrapper.sv] \
    [file join $script_dir axi4_lite_rom_wrapper.sv] \
    [file join $script_dir axi4_lite_ram_wrapper.sv] \
    $top_build \
]

# File Verilog biasa, termasuk seluruh dependency PicoRV32.
set v_files [list \
    [file join $script_dir picorv32.v] \
    [file join $script_dir picorv32_axi.v] \
    [file join $script_dir picorv32_axi_adapter.v] \
    [file join $script_dir picorv32_pcpi_div.v] \
    [file join $script_dir picorv32_pcpi_fastmul.v] \
    [file join $script_dir picorv32_pcpi_mul.v] \
    [file join $script_dir axi4_lite_interconnect_m1s4.v] \
    [file join $script_dir {axi4_lite_gpio.v}] \
    [file join $script_dir {axi4_lite_rom.v}] \
]

# Validasi seluruh source sebelum menjalankan konversi.
set firmware_file [file join $script_dir firmware.hex]
if {![file exists $firmware_file]} {
    error "File firmware.hex tidak ditemukan: $firmware_file"
}

foreach f [concat $sv_files $v_files] {
    if {![file exists $f]} {
        error "Source file tidak ditemukan: $f"
    }
}

set converted_sv [file join $build_dir converted_systemverilog.v]
set synth_netlist [file join $build_dir top_soc_picorv32_synth.v]
set synth_json [file join $build_dir top_soc_picorv32.json]
set synth_log [file join $build_dir yosys.log]

puts "Project directory : $script_dir"
puts "Build directory   : $build_dir"
puts "Top module        : top_soc_picorv32"

# sv2v meng-flatten/mengonversi konstruksi SystemVerilog yang didukung,
# termasuk interface/modport, agar dapat dibaca oleh frontend Verilog Yosys.
puts "\n=== Convert SystemVerilog using sv2v ==="
set sv2v_cmd [list sv2v]
foreach f $sv_files {
    lappend sv2v_cmd $f
}
if {[catch {exec {*}$sv2v_cmd > $converted_sv 2>@1} result]} {
    puts stderr $result
    error "Konversi sv2v gagal. Periksa dukungan interface/modport pada versi sv2v dan pesan error di atas."
}
puts "Hasil konversi: $converted_sv"

# Membentuk script perintah Yosys.
set ys_cmd "read_verilog [list $converted_sv]\n"
foreach f $v_files {
    append ys_cmd "read_verilog [list $f]\n"
}
append ys_cmd "hierarchy -check -top top_soc_picorv32\n"
append ys_cmd "proc\n"
append ys_cmd "opt\n"
append ys_cmd "memory\n"
append ys_cmd "opt\n"
append ys_cmd "check\n"
append ys_cmd "synth -top top_soc_picorv32\n"
append ys_cmd "check\n"
append ys_cmd "stat\n"
append ys_cmd "write_verilog -noattr [list $synth_netlist]\n"
append ys_cmd "write_json [list $synth_json]\n"

puts "\n=== Run Yosys synthesis ==="
if {[catch {exec yosys -p $ys_cmd > $synth_log 2>@1} result]} {
    puts stderr $result
    puts stderr "Log Yosys tersimpan di: $synth_log"
    error "Sintesis Yosys gagal. Periksa log tersebut."
}

puts "Sintesis selesai."
puts "Log       : $synth_log"
puts "Netlist   : $synth_netlist"
puts "JSON      : $synth_json"
