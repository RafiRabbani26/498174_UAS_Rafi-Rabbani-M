// ============================================================================
// top_soc_picorv32.sv -- Top level SoC PicoRV32 (Project UAS)
//
//   PicoRV32 --bus_picorv32--> AXI4-Lite Interconnect
//                                 m0 --bus_rom-----> ROM     0x0000_0000
//                                 m1 --bus_ram-----> RAM     0x0001_0000
//                                 m2 --bus_gpio----> GPIO    0x0002_0000
//                                 m3 --bus_tm1638--> TM1638  0x0003_0000
// ============================================================================
module top_soc_picorv32(
    input           clock,          // 12 MHz, pin 35
    input           reset,          // SW1 (pin 18), aktif HIGH
    inout  [15:0]   gpio,
    output          tm_stb,         // TM1638 STB
    output          tm_clk,         // TM1638 CLK
    inout           tm_dio,         // TM1638 DIO
    // salinan sinyal TM1638 untuk baris lubang PMOD1 yang satunya
    output          tm_stb_b,
    output          tm_clk_b,
    output          tm_dio_b
);
    wire clk = clock;

    // Power-on reset: CPU ditahan reset 255 clock setelah FPGA dikonfigurasi,
    // supaya start selalu bersih walau switch reset tidak disentuh.
    reg  [7:0] por_cnt = 8'd0;
    wire       por_done = &por_cnt;

    always @(posedge clk) begin
        if (reset)
            por_cnt <= 8'd0;
        else if (!por_done)
            por_cnt <= por_cnt + 8'd1;
    end

    wire rst_n = por_done;

    if_axi4_lite bus_picorv32(.clk(clk), .rst_n(rst_n));
    if_axi4_lite bus_rom(.clk(clk), .rst_n(rst_n));
    if_axi4_lite bus_ram(.clk(clk), .rst_n(rst_n));
    if_axi4_lite bus_gpio(.clk(clk), .rst_n(rst_n));
    if_axi4_lite bus_tm1638(.clk(clk), .rst_n(rst_n));
    
    picorv32_axi_wrapper u_picorv32_axi_wrapper (
        .clk(clk),
        .rstn(rst_n),
        .m0(bus_picorv32.master)
    );        
    axi4_lite_interconnect_m1s4_wrapper u_interconnect(
        .iCLK(clk),
        .iRST(rst_n),
        .s0(bus_picorv32.slave),
        .m0(bus_rom.master),
        .m1(bus_ram.master),
        .m2(bus_gpio.master),
        .m3(bus_tm1638.master)
    );
    axi4_lite_rom_wrapper u_axi4_lite_rom_wrapper(
        .clk(clk),
        .rst_n(rst_n),
        .s0(bus_rom.slave)
    );
    axi4_lite_ram_wrapper u_axi4_lite_ram_wrapper(
        .clk(clk),
        .rst_n(rst_n),
        .s0(bus_ram.slave)
    );
    
    axi4_lite_gpio_wrapper u_axi4_lite_gpio_wrapper(
        .clk(clk),
        .rstn(rst_n),
        .s0(bus_gpio.slave),
        .gpio(gpio),
        .gpio_dir()
    );

    assign tm_stb_b = tm_stb;
    assign tm_clk_b = tm_clk;
    assign tm_dio_b = tm_dio;

    axi_tm1638_wrapper u_axi_tm1638_wrapper(
        .clk(clk),
        .rst_n(rst_n),
        .s0(bus_tm1638.slave),
        .tm_stb(tm_stb),
        .tm_clk(tm_clk),
        .tm_dio(tm_dio)
    );
    
endmodule
