module axi4_lite_rom #(
    parameter integer DATA_WIDTH = 32,
    parameter integer ADDR_WIDTH = 32,
    parameter integer MEM_DEPTH = 1024,     // 4 KB (1024 word) -> 8 blok EBR iCE40UP5K
`ifdef SIM_FIRMWARE
    parameter INIT_FILE = "firmware_sim.hex"  // dipakai oleh "make sim" (tunda lebih pendek)
`else
    parameter INIT_FILE = "firmware.hex"
`endif
    )
(
    input         clk,
    input         rst_n,

    /* AXI4-Lite Interface (Read-Only) */

    // Channel Read Address
    input  [31:0] axi_araddr,
    input         axi_arvalid,
    output        axi_arready,
    
    // Channel Read Data
    output [31:0] axi_rdata,
    output        axi_rvalid,
    input         axi_rready    
);

    // ===============================
    // ROM memory (4 KB)
    // firmware.hex berisi SATU WORD 32-bit per baris (sesuai lebar mem).
    // ===============================
    localparam integer AW = $clog2(MEM_DEPTH);   // lebar alamat word

    reg [DATA_WIDTH-1:0] mem [0:MEM_DEPTH-1];

    // ===============================
    // ROM initialization
    // Initialize memory from the .hex file
    // ===============================
    // initial begin
    //     $readmemh("demo_led_berkedip_xcelium_v2.hex", mem);
    // end


    integer i;
    initial begin
        // for (i=0; i<MEM_DEPTH; i=i+1) mem[i] = {DATA_WIDTH{1'b0}};
        if (INIT_FILE != "") $readmemh(INIT_FILE, mem);
    end

    

    // ===============================
    // AXI Read logic
    // ===============================

    reg [31:0] rdata_r;              // registered read data -> infer BRAM
    reg        read_en;

    always @(posedge clk) begin
        if (!rst_n) begin
            read_en <= 1'b0;
        end
        else if (axi_arvalid && axi_arready) begin
            rdata_r <= mem[axi_araddr[AW+1:2]]; // baca SINKRON (word aligned) -> BRAM
            read_en <= 1'b1;
        end
        else if (axi_rvalid && axi_rready) begin
            read_en <= 1'b0;
        end
    end

    assign axi_arready = ~read_en;
    assign axi_rvalid  = read_en;
    assign axi_rdata   = rdata_r;

endmodule
