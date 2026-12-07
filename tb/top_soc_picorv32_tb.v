// ============================================================================
// top_soc_picorv32_tb.v -- testbench SoC PicoRV32 + TM1638 (make sim)
//
// Testbench mendengarkan pin STB/CLK/DIO seperti modul TM1638 sungguhan,
// merakit kembali byte yang dikirim, lalu mencetak isi display setiap kali
// berubah. Jika SoC bekerja, display akan menampilkan angka 12345678.
// ============================================================================
`timescale 1ns / 1ps

module top_soc_picorv32_tb;

    reg         clock = 1'b0;
    reg         reset = 1'b1;
    wire [15:0] gpio;
    wire        tm_stb, tm_clk, tm_dio;

    pulldown (tm_dio);          // saat dibaca: tidak ada tombol ditekan

    top_soc_picorv32 dut (
        .clock (clock),
        .reset (reset),
        .gpio  (gpio),
        .tm_stb(tm_stb),
        .tm_clk(tm_clk),
        .tm_dio(tm_dio)
    );

    always #41.667 clock = ~clock;      // 12 MHz

    // ---------------- dekoder protokol TM1638 ----------------
    reg  [7:0]  shreg;
    reg  [7:0]  cmd;
    reg  [7:0]  data [0:15];
    reg  [63:0] disp_str;
    reg  [63:0] last_str;
    reg  [7:0]  leds;
    integer     nbit, nbyte, i, n_update;

    function [7:0] seg2char;
        input [6:0] s;
        begin
            case (s)
                7'h3F: seg2char = "0";  7'h06: seg2char = "1";
                7'h5B: seg2char = "2";  7'h4F: seg2char = "3";
                7'h66: seg2char = "4";  7'h6D: seg2char = "5";
                7'h7D: seg2char = "6";  7'h07: seg2char = "7";
                7'h7F: seg2char = "8";  7'h6F: seg2char = "9";
                7'h77: seg2char = "A";  7'h7C: seg2char = "b";
                7'h39: seg2char = "C";  7'h5E: seg2char = "d";
                7'h79: seg2char = "E";  7'h71: seg2char = "F";
                7'h00: seg2char = " ";
                default: seg2char = "?";
            endcase
        end
    endfunction

    initial begin
        nbit = 0; nbyte = 0; cmd = 8'h00; last_str = 64'h0; n_update = 0;
    end

    always @(negedge tm_stb) begin
        nbit  = 0;
        nbyte = 0;
    end

    always @(posedge tm_clk) begin
        if (tm_stb === 1'b0) begin
            shreg = {tm_dio, shreg[7:1]};           // LSB dulu
            nbit  = nbit + 1;
            if (nbit == 8) begin
                nbit = 0;
                if (nbyte == 0)
                    cmd = shreg;
                else if (nbyte <= 16)
                    data[nbyte-1] = shreg;
                nbyte = nbyte + 1;
            end
        end
    end

    always @(posedge tm_stb) begin
        if (cmd == 8'hC0 && nbyte == 17) begin
            for (i = 0; i < 8; i = i + 1) begin
                disp_str[63-8*i -: 8] = seg2char(data[2*i][6:0]);
                leds[7-i]             = data[2*i+1][0];
            end
            if (disp_str != last_str) begin
                $display("%9.3f ms | TM1638 DISPLAY = %s | LED1..8 = %b | GPIO[0] (LED merah) = %b",
                         $realtime / 1.0e6, disp_str, leds, gpio[0]);
                last_str = disp_str;
                n_update = n_update + 1;
            end
        end
        cmd = 8'h00;
    end

    // ---------------- jalannya simulasi ----------------
    initial begin
        $dumpfile("top_soc_picorv32_tb.vcd");
        $dumpvars(1, top_soc_picorv32_tb);
        $display("=== Simulasi SoC PicoRV32 + TM1638 ===");
        #2000;
        reset = 1'b0;
        #30_000_000;                    // 30 ms waktu simulasi
        if (last_str == "12345678")
            $display("=== HASIL: display menampilkan 12345678 -> SoC BERJALAN ===");
        else
            $display("=== HASIL: display menampilkan '%s' (bukan 12345678) -> periksa desain ===", last_str);
        $finish;
    end

endmodule
