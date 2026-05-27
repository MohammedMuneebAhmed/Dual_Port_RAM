`include "ram.sv"
// ============================================================================
// PARAMETERIZED MULTI-BANK TOP MODULE
// DEPTH PARTITIONED MEMORY
// MEMORY STORES ECC DATA
// OUTPUT RETURNS CORRECTED RAW DATA
// ============================================================================

module multi_ram #(

    // ========================================================================
    // TOTAL MEMORY PARAMETERS
    // ========================================================================

    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8,
    parameter NUM_BANKS        = 4,

    // ========================================================================
    // RAM PARAMETERS
    // ========================================================================

    parameter WRITE_LATENCY    = 2,
    parameter READ_LATENCY     = 2,

    // ========================================================================
    // ECC PARAMETERS
    // ========================================================================

    parameter PARITY_BITS      =
                calc_parity_bits(DATA_WIDTH),

    parameter ECC_WIDTH        =
                DATA_WIDTH + PARITY_BITS,

    // ========================================================================
    // DERIVED PARAMETERS
    // ========================================================================

    parameter BANK_SEL_BITS    =
                $clog2(NUM_BANKS),

    parameter BANK_ADDR_WIDTH  =
                TOTAL_ADDR_WIDTH - BANK_SEL_BITS

)(

    // ========================================================================
    // PORT A
    // ========================================================================

    input  [TOTAL_ADDR_WIDTH-1:0]
            i_addra,

    input  [DATA_WIDTH-1:0]
            i_dina,

    input   i_clka,
    input   i_ena,
    input   i_wea,

    output [DATA_WIDTH-1:0]
            o_douta,

    //output  o_errora,

    // ========================================================================
    // PORT B
    // ========================================================================

    input  [TOTAL_ADDR_WIDTH-1:0]
            i_addrb,

    input  [DATA_WIDTH-1:0]
            i_dinb,

    input   i_clkb,
    input   i_enb,
    input   i_web,

    output [DATA_WIDTH-1:0]
            o_doutb

    //output  o_errorb

);

    // ========================================================================
    // FUNCTION : PARITY BIT CALCULATION
    // ========================================================================

    function integer calc_parity_bits;

        input integer data_bits;

        integer r;

        begin

            r = 0;

            while((2**r) < (data_bits + r + 1))
                r = r + 1;

            calc_parity_bits = r;

        end

    endfunction

    // ========================================================================
    // BANK SELECTION
    // ========================================================================

    wire [BANK_SEL_BITS-1:0] bank_sel_a;
    wire [BANK_SEL_BITS-1:0] bank_sel_b;

    assign bank_sel_a =
            i_addra[TOTAL_ADDR_WIDTH-1:
                    BANK_ADDR_WIDTH];

    assign bank_sel_b =
            i_addrb[TOTAL_ADDR_WIDTH-1:
                    BANK_ADDR_WIDTH];

    // ========================================================================
    // LOCAL ADDRESSES
    // ========================================================================

    wire [BANK_ADDR_WIDTH-1:0]
        local_addra;

    wire [BANK_ADDR_WIDTH-1:0]
        local_addrb;

    assign local_addra =
            i_addra[BANK_ADDR_WIDTH-1:0];

    assign local_addrb =
            i_addrb[BANK_ADDR_WIDTH-1:0];

    // ========================================================================
    // BANK OUTPUTS
    // ========================================================================

    wire [DATA_WIDTH-1:0]
        douta_bank [0:NUM_BANKS-1];

    wire [DATA_WIDTH-1:0]
        doutb_bank [0:NUM_BANKS-1];

    // ========================================================================
    // BANK ERROR OUTPUTS
    // ========================================================================

    wire errora_bank [0:NUM_BANKS-1];
    wire errorb_bank [0:NUM_BANKS-1];

    // ========================================================================
    // GENERATE RAM BANKS
    // ========================================================================

    genvar i;

    generate

        for(i=0;i<NUM_BANKS;i=i+1)
        begin : RAM_BANKS

            // ================================================================
            // BANK ENABLES
            // ================================================================

            wire ena_bank;
            wire enb_bank;

            assign ena_bank =
                    i_ena &&
                    (bank_sel_a == i);

            assign enb_bank =
                    i_enb &&
                    (bank_sel_b == i);

            // ================================================================
            // RAM INSTANCE
            // ================================================================

            ram #(

                .ADDR_WIDTH    (BANK_ADDR_WIDTH),
                .DATA_WIDTH    (DATA_WIDTH),
                .WRITE_LATENCY (WRITE_LATENCY),
                .READ_LATENCY  (READ_LATENCY)

            ) u_ram (

                // ------------------------------------------------------------
                // PORT A
                // ------------------------------------------------------------

                .i_addra (local_addra),
                .i_dina  (i_dina),
                .i_clka  (i_clka),
                .i_ena   (ena_bank),
                .i_wea   (i_wea),

                .o_douta (douta_bank[i]),
                

                // ------------------------------------------------------------
                // PORT B
                // ------------------------------------------------------------

                .i_addrb (local_addrb),
                .i_dinb  (i_dinb),
                .i_clkb  (i_clkb),
                .i_enb   (enb_bank),
                .i_web   (i_web),

                .o_doutb (doutb_bank[i])
              

            );

        end

    endgenerate

    // ========================================================================
    // READ BANK SELECT PIPELINE : PORT A
    // ========================================================================

    integer m;

    reg [BANK_SEL_BITS-1:0]
        bank_sel_a_pipe [0:READ_LATENCY];

    always @(posedge i_clka)
    begin

        bank_sel_a_pipe[0] <= bank_sel_a;

        for(m=1;m<=READ_LATENCY;m=m+1)
        begin

            bank_sel_a_pipe[m]
                <= bank_sel_a_pipe[m-1];

        end

    end

    // ========================================================================
    // READ BANK SELECT PIPELINE : PORT B
    // ========================================================================

    integer n;

    reg [BANK_SEL_BITS-1:0]
        bank_sel_b_pipe [0:READ_LATENCY];

    always @(posedge i_clkb)
    begin

        bank_sel_b_pipe[0] <= bank_sel_b;

        for(n=1;n<=READ_LATENCY;n=n+1)
        begin

            bank_sel_b_pipe[n]
                <= bank_sel_b_pipe[n-1];

        end

    end

    // ========================================================================
    // OUTPUT MUX
    // ========================================================================

    assign o_douta =
        (bank_sel_a_pipe[READ_LATENCY] < NUM_BANKS) ?
        douta_bank[bank_sel_a_pipe[READ_LATENCY]] :
        {DATA_WIDTH{1'b0}};

    assign o_doutb =
        (bank_sel_b_pipe[READ_LATENCY] < NUM_BANKS) ?
        doutb_bank[bank_sel_b_pipe[READ_LATENCY]] :
        {DATA_WIDTH{1'b0}};

    // ========================================================================
    // ERROR MUX
    // ========================================================================

  /*  assign o_errora =
        (bank_sel_a_pipe[READ_LATENCY] < NUM_BANKS) ?
        errora_bank[bank_sel_a_pipe[READ_LATENCY]] :
        1'b0;

   assign o_errorb =
       (bank_sel_b_pipe[READ_LATENCY] < NUM_BANKS) ?
        errorb_bank[bank_sel_b_pipe[READ_LATENCY]] :
        1'b0;
	*/

    // ========================================================================
    // PARAMETER VALIDATION
    // ========================================================================

    initial
    begin

        // --------------------------------------------------------------------
        // NUM_BANKS MUST BE POWER OF 2
        // --------------------------------------------------------------------

        if((NUM_BANKS & (NUM_BANKS - 1)) != 0)
        begin

            $fatal(1,
            "ERROR: NUM_BANKS (%0d) must be power of 2",
            NUM_BANKS);

        end

        // --------------------------------------------------------------------
        // ADDRESS WIDTH CHECK
        // --------------------------------------------------------------------

        if(TOTAL_ADDR_WIDTH <= BANK_SEL_BITS)
        begin

            $fatal(1,
            "ERROR: TOTAL_ADDR_WIDTH (%0d) too small",
            TOTAL_ADDR_WIDTH);

        end

    end

endmodule
