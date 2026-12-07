module axi4_lite_rom_wrapper (
        input         clk,
        input         rst_n,
        if_axi4_lite.slave s0
    );

    axi4_lite_rom u_axi4_lite_rom(
        .clk(clk),
        .rst_n(rst_n),
        .axi_araddr(s0.araddr),
        .axi_arvalid(s0.arvalid),
        .axi_arready(s0.arready),
        .axi_rdata(s0.rdata),
        .axi_rvalid(s0.rvalid),
        .axi_rready(s0.rready) 
    );

    // ROM tidak punya kanal tulis. Sinyal yang tidak di-drive harus diikat
    // ke nilai tetap; kalau dibiarkan mengambang, interconnect bisa membaca
    // BVALID/AWREADY palsu saat ROM sedang terpilih.
    assign s0.awready = 1'b0;
    assign s0.wready  = 1'b0;
    assign s0.bvalid  = 1'b0;
    assign s0.bresp   = 2'b00;
    assign s0.rresp   = 2'b00;    // OKAY

endmodule
