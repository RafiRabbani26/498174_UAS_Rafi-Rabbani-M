// ============================================================================
// axi_tm1638.v -- AXI4-Lite slave untuk modul LED&KEY TM1638
// TKEE262703 Digital IC Design -- Project UAS SoC PicoRV32
//
// Register map (offset dari base address slave, base = 0x0003_0000):
//   0x00 DISPLAY (R/W) : 8 digit heksadesimal, nibble [31:28] = digit paling
//                        kiri, nibble [3:0] = digit paling kanan.
//                        Hardware mengubah tiap nibble ke pola 7-segment.
//   0x04 LEDS    (R/W) : bit 0 = LED1 (kiri) ... bit 7 = LED8 (kanan)
//   0x08 KEYS    (R)   : bit 0 = S1 ... bit 7 = S8 (1 = ditekan)
//
// Driver TM1638 berjalan terus-menerus (refresh ~0,8 ms) tanpa campur tangan
// CPU. Satu putaran refresh:
//   1. STB=0, kirim 0x40 (mode tulis, alamat auto-increment), STB=1
//   2. STB=0, kirim 0xC0 (alamat 0), kirim 16 byte
//      (digit1, LED1, digit2, LED2, ..., digit8, LED8), STB=1
//   3. STB=0, kirim 0x8F (display ON, kecerahan maksimum), STB=1
//   4. STB=0, kirim 0x42 (baca tombol), lepas DIO, baca 4 byte, STB=1
// Data dikirim LSB dulu; DIO berubah saat CLK low, dibaca TM1638 saat CLK naik.
// ============================================================================
module axi_tm1638 #(
    parameter integer CLK_DIV = 24      // 12 MHz / 24 = 500 kHz per setengah bit
                                        // -> CLK TM1638 = 250 kHz (maks 1 MHz)
) (
    input  wire        clk,
    input  wire        rst_n,

    /* AXI4-Lite slave */
    input  wire [31:0] axi_awaddr,
    input  wire        axi_awvalid,
    output wire        axi_awready,
    input  wire [31:0] axi_wdata,
    input  wire [3:0]  axi_wstrb,
    input  wire        axi_wvalid,
    output wire        axi_wready,
    output wire [1:0]  axi_bresp,
    output reg         axi_bvalid,
    input  wire        axi_bready,
    input  wire [31:0] axi_araddr,
    input  wire        axi_arvalid,
    output wire        axi_arready,
    output reg  [31:0] axi_rdata,
    output wire [1:0]  axi_rresp,
    output reg         axi_rvalid,
    input  wire        axi_rready,

    /* pin modul TM1638 */
    output reg         tm_stb,
    output reg         tm_clk,
    inout  wire        tm_dio
);

    // ------------------------------------------------------------------
    // Register yang bisa diakses CPU
    // ------------------------------------------------------------------
    reg [31:0] reg_display;
    reg [7:0]  reg_led;
    reg [7:0]  keys;            // diisi oleh driver dari hasil baca TM1638

    // ------------------------------------------------------------------
    // AXI4-Lite: kanal tulis
    // AW dan W diterima bersamaan (picorv32 selalu mengirim keduanya
    // bersamaan), lalu BVALID = 1 sampai BREADY.
    // ------------------------------------------------------------------
    wire w_accept = axi_awvalid && axi_wvalid && !axi_bvalid;

    assign axi_awready = w_accept;
    assign axi_wready  = w_accept;
    assign axi_bresp   = 2'b00;         // OKAY

    always @(posedge clk) begin
        if (!rst_n) begin
            axi_bvalid  <= 1'b0;
            reg_display <= 32'h0000_0000;
            reg_led     <= 8'h00;
        end else begin
            if (w_accept) begin
                if (|axi_wstrb) begin
                    case (axi_awaddr[3:2])
                        2'd0: reg_display <= axi_wdata;
                        2'd1: reg_led     <= axi_wdata[7:0];
                        default: ;      // KEYS read-only
                    endcase
                end
                axi_bvalid <= 1'b1;
            end else if (axi_bvalid && axi_bready) begin
                axi_bvalid <= 1'b0;
            end
        end
    end

    // ------------------------------------------------------------------
    // AXI4-Lite: kanal baca
    // ------------------------------------------------------------------
    assign axi_arready = !axi_rvalid;
    assign axi_rresp   = 2'b00;         // OKAY

    always @(posedge clk) begin
        if (!rst_n) begin
            axi_rvalid <= 1'b0;
            axi_rdata  <= 32'h0000_0000;
        end else begin
            if (axi_arvalid && !axi_rvalid) begin
                case (axi_araddr[3:2])
                    2'd0:    axi_rdata <= reg_display;
                    2'd1:    axi_rdata <= {24'h000000, reg_led};
                    2'd2:    axi_rdata <= {24'h000000, keys};
                    default: axi_rdata <= 32'h0000_0000;
                endcase
                axi_rvalid <= 1'b1;
            end else if (axi_rvalid && axi_rready) begin
                axi_rvalid <= 1'b0;
            end
        end
    end

    // ------------------------------------------------------------------
    // Konversi nibble -> pola 7-segment (bit 6..0 = g f e d c b a)
    // ------------------------------------------------------------------
    function [6:0] seg7;
        input [3:0] n;
        begin
            case (n)
                4'h0: seg7 = 7'h3F;  4'h1: seg7 = 7'h06;
                4'h2: seg7 = 7'h5B;  4'h3: seg7 = 7'h4F;
                4'h4: seg7 = 7'h66;  4'h5: seg7 = 7'h6D;
                4'h6: seg7 = 7'h7D;  4'h7: seg7 = 7'h07;
                4'h8: seg7 = 7'h7F;  4'h9: seg7 = 7'h6F;
                4'hA: seg7 = 7'h77;  4'hB: seg7 = 7'h7C;
                4'hC: seg7 = 7'h39;  4'hD: seg7 = 7'h5E;
                4'hE: seg7 = 7'h79;  default: seg7 = 7'h71;   // F
            endcase
        end
    endfunction

    // nibble untuk digit ke-d (d = 0 paling kiri)
    function [3:0] digit_nibble;
        input [31:0] v;
        input [2:0]  d;
        begin
            case (d)
                3'd0: digit_nibble = v[31:28];
                3'd1: digit_nibble = v[27:24];
                3'd2: digit_nibble = v[23:20];
                3'd3: digit_nibble = v[19:16];
                3'd4: digit_nibble = v[15:12];
                3'd5: digit_nibble = v[11:8];
                3'd6: digit_nibble = v[7:4];
                default: digit_nibble = v[3:0];
            endcase
        end
    endfunction

    // ------------------------------------------------------------------
    // Pembangkit tick (setengah periode bit)
    // ------------------------------------------------------------------
    reg [7:0] div_cnt;
    wire      tick = (div_cnt == CLK_DIV - 1);

    always @(posedge clk) begin
        if (!rst_n)
            div_cnt <= 8'd0;
        else
            div_cnt <= tick ? 8'd0 : div_cnt + 8'd1;
    end

    // ------------------------------------------------------------------
    // Urutan langkah driver
    //   0      STB=0          22     STB=0
    //   1      kirim 0x40     23     kirim 0x8F
    //   2      STB=1          24     STB=1
    //   3      STB=0          25     STB=0
    //   4      kirim 0xC0     26     kirim 0x42
    //   5..20  kirim data     27     tunggu (DIO dilepas)
    //   21     STB=1          28..31 baca 4 byte tombol
    //                         32     STB=1
    //                         33     jeda, lalu kembali ke 0
    // ------------------------------------------------------------------
    reg [5:0] step;
    reg [2:0] bit_idx;
    reg       half;             // 0 = fase CLK low, 1 = fase CLK high
    reg [7:0] rx_byte;
    reg       dio_out;

    wire is_send = (step == 6'd1)  || (step == 6'd4)  ||
                   ((step >= 6'd5) && (step <= 6'd20)) ||
                   (step == 6'd23) || (step == 6'd26);
    wire is_read = (step >= 6'd28) && (step <= 6'd31);
    wire dio_oe  = !((step >= 6'd27) && (step <= 6'd33));

    // byte data ke-di (0..15): genap = digit, ganjil = LED
    wire [3:0] di   = step[3:0] - 4'd5;     // valid untuk step 5..20
    wire [2:0] dpos = di[3:1];

    reg [7:0] tx_byte;
    always @(*) begin
        case (step)
            6'd1:    tx_byte = 8'h40;
            6'd4:    tx_byte = 8'hC0;
            6'd23:   tx_byte = 8'h8F;
            6'd26:   tx_byte = 8'h42;
            default: tx_byte = di[0] ? {7'b0000000, reg_led[dpos]}
                                     : {1'b0, seg7(digit_nibble(reg_display, dpos))};
        endcase
    end

    // pin DIO dua arah
    assign tm_dio = dio_oe ? dio_out : 1'bz;
    wire   dio_in = tm_dio;

    always @(posedge clk) begin
        if (!rst_n) begin
            step    <= 6'd0;
            bit_idx <= 3'd0;
            half    <= 1'b0;
            tm_stb  <= 1'b1;
            tm_clk  <= 1'b1;
            dio_out <= 1'b1;
            rx_byte <= 8'h00;
            keys    <= 8'h00;
        end else if (tick) begin
            if (is_send || is_read) begin
                if (!half) begin
                    // fase 1: CLK low, pasang bit data
                    tm_clk <= 1'b0;
                    if (is_send)
                        dio_out <= tx_byte[bit_idx];
                    half <= 1'b1;
                end else begin
                    // fase 2: CLK naik (TM1638 membaca / kita membaca)
                    tm_clk <= 1'b1;
                    if (is_read)
                        rx_byte[bit_idx] <= dio_in;
                    half <= 1'b0;

                    if (bit_idx == 3'd7) begin
                        bit_idx <= 3'd0;
                        if (is_read) begin
                            // byte ke-k: bit0 = S(k+1), bit4 = S(k+5)
                            keys[{1'b0, step[1:0]}] <= rx_byte[0];
                            keys[{1'b1, step[1:0]}] <= rx_byte[4];
                        end
                        step <= step + 6'd1;
                    end else begin
                        bit_idx <= bit_idx + 3'd1;
                    end
                end
            end else begin
                // langkah kontrol: 1 tick per langkah
                case (step)
                    6'd0, 6'd3, 6'd22, 6'd25:  tm_stb <= 1'b0;
                    6'd2, 6'd21, 6'd24, 6'd32: tm_stb <= 1'b1;
                    default: ;
                endcase
                dio_out <= 1'b1;
                step    <= (step == 6'd33) ? 6'd0 : step + 6'd1;
            end
        end
    end

endmodule
