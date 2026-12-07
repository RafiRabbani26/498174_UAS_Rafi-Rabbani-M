yosys -import
plugin -i slang

set board_name $env(BOARD)
set project_name $env(PROJECT_NAME)
set top_level_project $env(TOP_LEVEL_PROJECT)
set dir_build $env(DIR_BUILD)
set dir_build_project $env(DIR_BUILD_PROJECT)
set dir_tcl $env(DIR_TCL)
set dir_rtl $env(DIR_RTL)
set dir_cons $env(DIR_CONS)
set dir_xdc $env(DIR_XDC)
set dir_pcf $env(DIR_PCF)

puts "project_name is: ${project_name}"
puts "top_level_project is: ${top_level_project}"
puts "dir_build is: ${dir_build}"
puts "dir_build_project is: ${dir_build_project}"
puts "dir_tcl is: ${dir_tcl}"
puts "dir_rtl is: ${dir_rtl}"
puts "dir_cons is: ${dir_cons}"


# set project
set top_level "${top_level_project}"
set top_level_tb "${top_level_project}_tb.v"

set dir_log "${dir_build_project}/log"
set dir_report "${dir_build_project}/report"
set dir_bitstream "${dir_build_project}/bitstream"

# set file constrains
set filename_pcf "${top_level_project}_${board_name}.pcf"

# set file bitstream
set filename_bitstream "${top_level_project}_${board_name}.bit"
set path_file_bitstream $dir_bitstream/$filename_bitstream



#Step 1: Reading RTL
# read_verilog -sv {*}[glob -directory "${dir_rtl}/${project_name}/interfaces"  *.sv]
# # read_slang {*}[glob -directory "${dir_rtl}/${project_name}/interfaces"  *.sv]
# read_verilog {*}[glob -directory "${dir_rtl}/${project_name}/interconnect"  *.v]
# read_verilog {*}[glob -directory "${dir_rtl}/${project_name}/peripherals"  *.v]
# read_verilog {*}[glob -directory "${dir_rtl}/${project_name}/picorv32"  *.v]
# read_slang {*}[glob -directory "${dir_rtl}/${project_name}/wrapper"  *.sv]
# read_slang {*}[glob -directory "${dir_rtl}/${project_name}"  *.sv]

read_slang    ${dir_rtl}/${project_name}/interfaces/if_axi4_lite.sv \
              ${dir_rtl}/${project_name}/top_soc_picorv32.sv \
              ${dir_rtl}/${project_name}/wrapper/axi4_lite_gpio_wrapper.sv \
              ${dir_rtl}/${project_name}/wrapper/axi4_lite_interconnect_m1s4_wrapper.sv \
              ${dir_rtl}/${project_name}/wrapper/axi4_lite_ram_wrapper.sv \
              ${dir_rtl}/${project_name}/wrapper/axi4_lite_rom_wrapper.sv \
              ${dir_rtl}/${project_name}/wrapper/picorv32_axi_wrapper.sv \
              ${dir_rtl}/${project_name}/peripherals/axi4_lite_gpio.v \
              ${dir_rtl}/${project_name}/peripherals/axi4_lite_ram.v \
              ${dir_rtl}/${project_name}/peripherals/axi4_lite_rom.v \
              ${dir_rtl}/${project_name}/peripherals/gpio.v \
              ${dir_rtl}/${project_name}/interconnect/axi4_lite_interconnect_m1s4.v \
              ${dir_rtl}/${project_name}/picorv32/picorv32_axi_adapter.v \
              ${dir_rtl}/${project_name}/picorv32/picorv32_axi.v \
              ${dir_rtl}/${project_name}/picorv32/picorv32_pcpi_div.v \
              ${dir_rtl}/${project_name}/picorv32/picorv32_pcpi_fastmul.v \
              ${dir_rtl}/${project_name}/picorv32/picorv32_pcpi_mul.v \
              ${dir_rtl}/${project_name}/picorv32/picorv32.v

# 3. Design Elaborate & Check
hierarchy -top ${top_level}
procs; # Executes Yosys RTL proc pass (aliased from 'proc')

# 4. Run synthesis targeting iCE40, specifying the top-level module
# synth_ice40 -top ${top_level} -json ${dir_build}/${dir_build_project}/${top_level}_netlist.json
synth_ice40 -top ${top_level} -json ${top_level}_netlist.json

#3. Optional: Write out intermediate netlists or reports
# 6. Print synthesis stats and save the gate-level netlist
stat
# write_verilog "${dir_build_project}/${top_level}_netlist.v"
# write_verilog -noattr "${dir_build}/${dir_build_project}/${top_level}_netlist_noattr.v"
#write_json  "${dir_build_project}/${top_level}_netlist.json"

#exec nextpnr-ice40 --up5k --package sg48 --json ${dir_build_project}/${top_level}_netlist.json --pcf ${dir_pcf}/${filename_pcf} --asc ${dir_build_project}/${top_level}.asc
#icepack $(TOP_LEVEL).asc $(DIR_BITSTREAM)/$(TOP_LEVEL)_$(BOARD_NAME).bin
