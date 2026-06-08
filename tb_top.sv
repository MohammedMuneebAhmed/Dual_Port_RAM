`include "top.sv"
`include "interface.sv"
`include "test.sv"

// ============================================================================
// TB_TOP
// ============================================================================

module tb_top;

    // ========================================================================
    // PARAMETERS
    // ========================================================================

    parameter TOTAL_ADDR_WIDTH = 5;
    parameter DATA_WIDTH       = 8;
    parameter NUM_BANKS        = 4;

    parameter WRITE_LATENCY    = 2;
    parameter READ_LATENCY     = 2;

    // ========================================================================
    // CLOCKS
    // ========================================================================

    bit clka;
    bit clkb;

    // ========================================================================
    // CLOCK GENERATION
    // ========================================================================

    initial
    begin

        clka = 0;

        forever #5 clka = ~clka;

    end

    initial
    begin

        clkb = 0;

        forever #7 clkb = ~clkb;

    end

    // ========================================================================
    // INTERFACE
    // ========================================================================

    inf #(

        .TOTAL_ADDR_WIDTH (TOTAL_ADDR_WIDTH),
        .DATA_WIDTH       (DATA_WIDTH),
	.WRITE_LATENCY    (WRITE_LATENCY),
	.READ_LATENCY     (READ_LATENCY)

    ) in (

        .clka (clka),
        .clkb (clkb)

    );

    // ========================================================================
    // DUT
    // ========================================================================

    top #(

        .TOTAL_ADDR_WIDTH (TOTAL_ADDR_WIDTH),
        .DATA_WIDTH       (DATA_WIDTH),
        .NUM_BANKS        (NUM_BANKS),

        .WRITE_LATENCY    (WRITE_LATENCY),
        .READ_LATENCY     (READ_LATENCY)

    ) dut (

        // --------------------------------------------------------------------
        // PORT A
        // --------------------------------------------------------------------

        .i_addra (in.addra),
        .i_dina  (in.dina),
        .i_clka  (in.clka),
        .i_ena   (in.ena),
        .i_wea   (in.wea),

        .o_douta (in.douta),

        // --------------------------------------------------------------------
        // PORT B
        // --------------------------------------------------------------------

        .i_addrb (in.addrb),
        .i_dinb  (in.dinb),
        .i_clkb  (in.clkb),
        .i_enb   (in.enb),
        .i_web   (in.web),

        .o_doutb (in.doutb)

    );

    // ========================================================================
    // TEST
    // ========================================================================

    test t0(in);
    // ========================================================================
    // TIMEOUT
    // ========================================================================
// ========================================================================
// ECC ERROR INJECTION (FOR SYNDROME COVERAGE)
// ========================================================================

// ========================================================================
// ECC ERROR INJECTION FOR SYNDROME TOGGLE COVERAGE
// ========================================================================

initial
begin
    

    // bit0 -> syndrome[0]
    force dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][0] =
          ~dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][0];
    #20;
    release dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][0];

    // bit2 -> syndrome[1]
    force dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[1][2] =
          ~dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[1][2];
    #20;
    release dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[1][2];

    // bit5 -> syndrome[2]
    force dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[2][5] =
          ~dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[2][5];
    #20;
    release dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[2][5];

    // bit9 -> syndrome[3]
    force dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[3][9] =
          ~dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[3][9];
    #20;
    release dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[3][9];

    $display("ECC multi-bit injections done");
end
// =====================================================================
// FORCE ONE FAIL CASE
// =====================================================================

initial
begin
    // wait until writes complete
    #3000;

    // Corrupt same stored word with TWO bit flips
    force dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][0] =
          ~dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][0];

    force dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][3] =
          ~dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][3];

    #20;

    release dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][0];
    release dut.u_multi_ram.RAM_BANKS[0].u_ram.mem[0][3];

    $display("Injected double-bit error for forced FAIL");
end
    initial
    begin

        #11000;

        $display("======================================");
        $display("TIMEOUT");
        $display("======================================");
#20;
        $finish;

    end

endmodule
