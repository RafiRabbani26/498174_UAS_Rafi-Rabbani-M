# =============================================================================
# top_soc_picorv32.tcl -- sintesis RTL SoC PicoRV32 menjadi netlist (Yosys)
# Dipanggil oleh Makefile:  make syn
#   (yosys -m slang -p "tcl ../../tcl/top_soc_picorv32.tcl", dijalankan dari
#    folder build/build_soc_picorv32)
# Output: top_soc_picorv32_netlist.json (untuk nextpnr-ice40)
# =============================================================================
yosys -import
plugin -i slang

set board_name        $env(BOARD)
set project_name      $env(PROJECT_NAME)
set top_level         $env(TOP_LEVEL_PROJECT)
set dir_rtl           $env(DIR_RTL)
set rtl               ${dir_rtl}/${project_name}

puts "project_name : ${project_name}"
puts "top_level    : ${top_level}"
puts "board        : ${board_name}"

# Salin firmware ke folder build, supaya $readmemh("firmware.hex") pasti
# menemukan filenya walaupun yosys dijalankan dari folder build.
file copy -force ${rtl}/peripherals/firmware.hex firmware.hex

# 1. Baca RTL (SystemVerilog interface dibaca oleh plugin slang)
read_slang    ${rtl}/interfaces/if_axi4_lite.sv \
              ${rtl}/top_soc_picorv32.sv \
              ${rtl}/wrapper/axi4_lite_gpio_wrapper.sv \
              ${rtl}/wrapper/axi4_lite_interconnect_m1s4_wrapper.sv \
              ${rtl}/wrapper/axi4_lite_ram_wrapper.sv \
              ${rtl}/wrapper/axi4_lite_rom_wrapper.sv \
              ${rtl}/wrapper/axi_tm1638_wrapper.sv \
              ${rtl}/wrapper/picorv32_axi_wrapper.sv \
              ${rtl}/peripherals/axi4_lite_gpio.v \
              ${rtl}/peripherals/axi4_lite_ram.v \
              ${rtl}/peripherals/axi4_lite_rom.v \
              ${rtl}/peripherals/axi_tm1638.v \
              ${rtl}/interconnect/axi4_lite_interconnect_m1s4.v \
              ${rtl}/picorv32/picorv32_axi_adapter.v \
              ${rtl}/picorv32/picorv32_axi.v \
              ${rtl}/picorv32/picorv32_pcpi_div.v \
              ${rtl}/picorv32/picorv32_pcpi_fastmul.v \
              ${rtl}/picorv32/picorv32_pcpi_mul.v \
              ${rtl}/picorv32/picorv32.v

# 2. Elaborasi dan cek hierarki
hierarchy -check -top ${top_level}
procs

# 3. Sintesis untuk iCE40
synth_ice40 -top ${top_level} -json ${top_level}_netlist.json

# 4. Laporan pemakaian resource
stat
