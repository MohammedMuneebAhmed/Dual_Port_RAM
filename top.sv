`include "multi_ram.sv"
// ============================================================================
// TOP MODULE
// ============================================================================

module top #(

    // ========================================================================
    // PARAMETERS
    // ========================================================================

    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8,
    parameter NUM_BANKS        = 4,

    parameter WRITE_LATENCY    = 2,
    parameter READ_LATENCY     = 2

)(

    // ========================================================================
    // PORT A
    // ========================================================================

    input  [TOTAL_ADDR_WIDTH-1:0] i_addra,
    input  [DATA_WIDTH-1:0]       i_dina,
    input                         i_clka,
    input                         i_ena,
    input                         i_wea,

    output [DATA_WIDTH-1:0]       o_douta,

    // ========================================================================
    // PORT B
    // ========================================================================

    input  [TOTAL_ADDR_WIDTH-1:0] i_addrb,
    input  [DATA_WIDTH-1:0]       i_dinb,
    input                         i_clkb,
    input                         i_enb,
    input                         i_web,

    output [DATA_WIDTH-1:0]       o_doutb

);

    // ========================================================================
    // MULTI RAM INSTANCE
    // ========================================================================

    multi_ram #(

        .TOTAL_ADDR_WIDTH (TOTAL_ADDR_WIDTH),
        .DATA_WIDTH       (DATA_WIDTH),
        .NUM_BANKS        (NUM_BANKS),

        .WRITE_LATENCY    (WRITE_LATENCY),
        .READ_LATENCY     (READ_LATENCY)

    ) u_multi_ram (

        // --------------------------------------------------------------------
        // PORT A
        // --------------------------------------------------------------------

        .i_addra (i_addra),
        .i_dina  (i_dina),
        .i_clka  (i_clka),
        .i_ena   (i_ena),
        .i_wea   (i_wea),

        .o_douta (o_douta),

        // --------------------------------------------------------------------
        // PORT B
        // --------------------------------------------------------------------

        .i_addrb (i_addrb),
        .i_dinb  (i_dinb),
        .i_clkb  (i_clkb),
        .i_enb   (i_enb),
        .i_web   (i_web),

        .o_doutb (o_doutb)

    );

endmodule
