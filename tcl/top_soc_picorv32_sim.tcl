# =============================================================================
# top_soc_picorv32_sim.tcl -- menyiapkan model simulasi untuk iVerilog
# Dipanggil oleh Makefile:  make sim
#
# iVerilog belum mendukung SystemVerilog interface. Karena itu RTL dibaca
# dengan plugin slang, dielaborasi oleh Yosys (tanpa sintesis ke gerbang),
# lalu ditulis ulang sebagai Verilog biasa: top_soc_picorv32_sim.v
# ROM memakai firmware_sim.hex (tunda pendek) lewat define SIM_FIRMWARE.
# =============================================================================
yosys -import
plugin -i slang

set project_name      $env(PROJECT_NAME)
set top_level         $env(TOP_LEVEL_PROJECT)
set dir_rtl           $env(DIR_RTL)
set rtl               ${dir_rtl}/${project_name}

file copy -force ${rtl}/peripherals/firmware_sim.hex firmware_sim.hex

read_slang -D SIM_FIRMWARE \
              ${rtl}/interfaces/if_axi4_lite.sv \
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

hierarchy -check -top ${top_level}
procs
memory -nomap
opt_clean
write_verilog -noattr ${top_level}_sim.v
