`include "hamming_encoder.sv"
`include "hamming_decoder.sv"
// ============================================================================
// DUAL PORT RAM WITH PARAMETERIZED HAMMING ECC
// ============================================================================
/*
module ram #(
    parameter ADDR_WIDTH    = 3,
    parameter DATA_WIDTH    = 8,
    parameter WRITE_LATENCY = 2,
    parameter READ_LATENCY  = 2,

    parameter PARITY_BITS   = calc_parity_bits(DATA_WIDTH),

    parameter ECC_WIDTH     = DATA_WIDTH + PARITY_BITS
)(
    // ========================================================================
    // PORT A
    // ========================================================================

    input  [ADDR_WIDTH-1:0] i_addra,
    input  [ECC_WIDTH-1:0]  i_dina,
    input                   i_clka,
    input                   i_ena,
    input                   i_wea,
    output reg [ECC_WIDTH-1:0] o_douta,

    // ========================================================================
    // PORT B
    // ========================================================================

    input  [ADDR_WIDTH-1:0] i_addrb,
    input  [ECC_WIDTH-1:0]  i_dinb,
    input                   i_clkb,
    input                   i_enb,
    input                   i_web,
    output reg [ECC_WIDTH-1:0] o_doutb
);

    // ========================================================================
    // FUNCTION : CALCULATE PARITY BITS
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
    // VARIABLES
    // ========================================================================

    integer i,j,k,l;

    // ========================================================================
    // MEMORY STORES RAW DATA ONLY
    // ========================================================================

    reg [DATA_WIDTH-1:0]
        mem [0:(1<<ADDR_WIDTH)-1];

    // ========================================================================
    // WRITE PIPELINE A
    // ========================================================================

    reg                         wr_ena   [WRITE_LATENCY-1:0];
    reg                         wr_wea   [WRITE_LATENCY-1:0];
    reg [ADDR_WIDTH-1:0]        wr_addra [WRITE_LATENCY-1:0];
    reg [DATA_WIDTH-1:0]        wr_dina  [WRITE_LATENCY-1:0];

    // ========================================================================
    // READ PIPELINE A
    // ========================================================================

    reg [ADDR_WIDTH-1:0]
        rd_addra [READ_LATENCY-1:0];

    reg
        rd_valida [READ_LATENCY-1:0];

    // ========================================================================
    // WRITE PIPELINE B
    // ========================================================================

    reg                         wr_enb   [WRITE_LATENCY-1:0];
    reg                         wr_web   [WRITE_LATENCY-1:0];
    reg [ADDR_WIDTH-1:0]        wr_addrb [WRITE_LATENCY-1:0];
    reg [DATA_WIDTH-1:0]        wr_dinb  [WRITE_LATENCY-1:0];

    // ========================================================================
    // READ PIPELINE B
    // ========================================================================

    reg [ADDR_WIDTH-1:0]
        rd_addrb [READ_LATENCY-1:0];

    reg
        rd_validb [READ_LATENCY-1:0];

    // ========================================================================
    // DECODER OUTPUTS
    // ========================================================================

    wire [DATA_WIDTH-1:0] corrected_dina;
    wire [DATA_WIDTH-1:0] corrected_dinb;

    wire error_a;
    wire error_b;

    // ========================================================================
    // ENCODER OUTPUTS
    // ========================================================================

    wire [ECC_WIDTH-1:0] encoded_douta;
    wire [ECC_WIDTH-1:0] encoded_doutb;

    // ========================================================================
    // HAMMING DECODER : PORT A
    // ========================================================================

    hamming_decoder #(
        .DATA_WIDTH(DATA_WIDTH)
    ) dec_a (
        .i_encoded(i_dina),
        .o_data(corrected_dina),
        .o_error(error_a)
    );

    // ========================================================================
    // HAMMING DECODER : PORT B
    // ========================================================================

    hamming_decoder #(
        .DATA_WIDTH(DATA_WIDTH)
    ) dec_b (
        .i_encoded(i_dinb),
        .o_data(corrected_dinb),
        .o_error(error_b)
    );

    // ========================================================================
    // WRITE PORT A
    // ========================================================================

    always @(posedge i_clka)
    begin

        wr_addra[0] <= i_addra;
        wr_dina [0] <= corrected_dina;
        wr_ena  [0] <= i_ena;
        wr_wea  [0] <= i_wea;

        for(i=1;i<WRITE_LATENCY;i=i+1)
        begin

            wr_addra[i] <= wr_addra[i-1];
            wr_dina [i] <= wr_dina [i-1];
            wr_ena  [i] <= wr_ena  [i-1];
            wr_wea  [i] <= wr_wea  [i-1];

        end

        if(wr_ena[WRITE_LATENCY-1] &&
           wr_wea[WRITE_LATENCY-1])

            mem[wr_addra[WRITE_LATENCY-1]]
                <= wr_dina[WRITE_LATENCY-1];

    end

    // ========================================================================
    // READ PORT A
    // ========================================================================

    always @(posedge i_clka)
    begin

        rd_valida[0] <= i_ena & ~i_wea;

        rd_addra[0] <= i_addra;

        for(j=1;j<READ_LATENCY;j=j+1)
        begin

            rd_valida[j] <= rd_valida[j-1];

            rd_addra[j] <= rd_addra[j-1];

        end

        if(rd_valida[READ_LATENCY-1])
            o_douta <= encoded_douta;
       
    end

    // ========================================================================
    // WRITE PORT B
    // ========================================================================

    always @(posedge i_clkb)
    begin

        wr_addrb[0] <= i_addrb;
        wr_dinb [0] <= corrected_dinb;
        wr_enb  [0] <= i_enb;

        // --------------------------------------------------------------------
        // WRITE COLLISION PROTECTION
        // --------------------------------------------------------------------

        wr_web[0] <=
            (i_addra != i_addrb) ?
                i_web :
                (i_wea == 0 || i_ena == 0) ?
                    i_web :
                    1'b0;

        for(k=1;k<WRITE_LATENCY;k=k+1)
        begin

            wr_addrb[k] <= wr_addrb[k-1];
            wr_dinb [k] <= wr_dinb [k-1];
            wr_enb  [k] <= wr_enb  [k-1];
            wr_web  [k] <= wr_web  [k-1];

        end

        if(wr_enb[WRITE_LATENCY-1] &&
           wr_web[WRITE_LATENCY-1])

            mem[wr_addrb[WRITE_LATENCY-1]]
                <= wr_dinb[WRITE_LATENCY-1];

    end

    // ========================================================================
    // READ PORT B
    // ========================================================================

    always @(posedge i_clkb)
    begin

        rd_validb[0] <= i_enb & ~i_web;

        rd_addrb[0] <= i_addrb;

        for(l=1;l<READ_LATENCY;l=l+1)
        begin

            rd_validb[l] <= rd_validb[l-1];

            rd_addrb[l] <= rd_addrb[l-1];

        end

        if(rd_validb[READ_LATENCY-1])
            o_doutb <= encoded_doutb;
       
    end

    // ========================================================================
    // HAMMING ENCODER : PORT A
    // ========================================================================

    hamming_encoder #(
        .DATA_WIDTH(DATA_WIDTH)
    ) enc_a (
        .i_data(mem[rd_addra[READ_LATENCY-1]]),
        .o_encoded(encoded_douta)
    );

    // ========================================================================
    // HAMMING ENCODER : PORT B
    // ========================================================================

    hamming_encoder #(
        .DATA_WIDTH(DATA_WIDTH)
    ) enc_b (
        .i_data(mem[rd_addrb[READ_LATENCY-1]]),
        .o_encoded(encoded_doutb)
    );

endmodule */

// ============================================================================
// DUAL PORT RAM WITH PARAMETERIZED HAMMING ECC
// MEMORY STORES ENCODED DATA
// OUTPUT RETURNS DECODED/CORRECTED DATA
// ============================================================================

module ram #(

    parameter ADDR_WIDTH    = 3,
    parameter DATA_WIDTH    = 8,

    parameter WRITE_LATENCY = 2,
    parameter READ_LATENCY  = 2,

    parameter PARITY_BITS   =
                calc_parity_bits(DATA_WIDTH),

    parameter ECC_WIDTH     =
                DATA_WIDTH + PARITY_BITS

)(

    // ========================================================================
    // PORT A
    // ========================================================================

    input  [ADDR_WIDTH-1:0] i_addra,
    input  [DATA_WIDTH-1:0] i_dina,
    input                   i_clka,
    input                   i_ena,
    input                   i_wea,

    output reg [DATA_WIDTH-1:0]
                              o_douta,

    //output                    o_errora,

    // ========================================================================
    // PORT B
    // ========================================================================

    input  [ADDR_WIDTH-1:0] i_addrb,
    input  [DATA_WIDTH-1:0] i_dinb,
    input                   i_clkb,
    input                   i_enb,
    input                   i_web,

    output reg [DATA_WIDTH-1:0]
                              o_doutb

   // output                    o_errorb

);

    // ========================================================================
    // FUNCTION : CALCULATE PARITY BITS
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
    // VARIABLES
    // ========================================================================

    integer i,j,k,l;

    // ========================================================================
    // MEMORY STORES ECC DATA
    // ========================================================================

    reg [ECC_WIDTH-1:0]
        mem [0:(1<<ADDR_WIDTH)-1];

    // ========================================================================
    // ENCODED INPUT DATA
    // ========================================================================

    wire [ECC_WIDTH-1:0] encoded_dina;
    wire [ECC_WIDTH-1:0] encoded_dinb;

    // ========================================================================
    // WRITE PIPELINE A
    // ========================================================================

    reg                         wr_ena   [0:WRITE_LATENCY-1];
    reg                         wr_wea   [0:WRITE_LATENCY-1];

    reg [ADDR_WIDTH-1:0]
        wr_addra [0:WRITE_LATENCY-1];

    reg [ECC_WIDTH-1:0]
        wr_dina  [0:WRITE_LATENCY-1];

    // ========================================================================
    // READ PIPELINE A
    // ========================================================================

    reg [ADDR_WIDTH-1:0]
        rd_addra [0:READ_LATENCY-1];

    reg
        rd_valida [0:READ_LATENCY-1];

    // ========================================================================
    // WRITE PIPELINE B
    // ========================================================================

    reg                         wr_enb   [0:WRITE_LATENCY-1];
    reg                         wr_web   [0:WRITE_LATENCY-1];

    reg [ADDR_WIDTH-1:0]
        wr_addrb [0:WRITE_LATENCY-1];

    reg [ECC_WIDTH-1:0]
        wr_dinb  [0:WRITE_LATENCY-1];

    // ========================================================================
    // READ PIPELINE B
    // ========================================================================

    reg [ADDR_WIDTH-1:0]
        rd_addrb [0:READ_LATENCY-1];

    reg
        rd_validb [0:READ_LATENCY-1];

    // ========================================================================
    // MEMORY READ DATA
    // ========================================================================

    wire [ECC_WIDTH-1:0] mem_douta;
    wire [ECC_WIDTH-1:0] mem_doutb;

    // ========================================================================
    // DECODED OUTPUT DATA
    // ========================================================================

    wire [DATA_WIDTH-1:0] corrected_douta;
    wire [DATA_WIDTH-1:0] corrected_doutb;

    // ========================================================================
    // ERROR FLAGS
    // ========================================================================

    wire error_a;
    wire error_b;

   // assign o_errora = error_a;
    //assign o_errorb = error_b;

    // ========================================================================
    // INPUT HAMMING ENCODER : PORT A
    // ========================================================================

    hamming_encoder #(
        .DATA_WIDTH(DATA_WIDTH)
    ) enc_a (

        .i_data(i_dina),
        .o_encoded(encoded_dina)

    );

    // ========================================================================
    // INPUT HAMMING ENCODER : PORT B
    // ========================================================================

    hamming_encoder #(
        .DATA_WIDTH(DATA_WIDTH)
    ) enc_b (

        .i_data(i_dinb),
        .o_encoded(encoded_dinb)

    );

    // ========================================================================
    // WRITE PORT A
    // ========================================================================

    generate

    if(WRITE_LATENCY == 0)
    begin : WRITE_A_ZERO

        always @(posedge i_clka)
        begin

            if(i_ena && i_wea)
            begin

                mem[i_addra] <= encoded_dina;

            end

        end

    end

    else
    begin : WRITE_A_PIPE

        always @(posedge i_clka)
        begin

            wr_addra[0] <= i_addra;
            wr_dina [0] <= encoded_dina;
            wr_ena  [0] <= i_ena;
            wr_wea  [0] <= i_wea;

            for(i=1;i<WRITE_LATENCY;i=i+1)
            begin

                wr_addra[i] <= wr_addra[i-1];
                wr_dina [i] <= wr_dina [i-1];
                wr_ena  [i] <= wr_ena  [i-1];
                wr_wea  [i] <= wr_wea  [i-1];

            end

            if(wr_ena[WRITE_LATENCY-1] &&
               wr_wea[WRITE_LATENCY-1])

            begin

                mem[wr_addra[WRITE_LATENCY-1]]
                    <= wr_dina[WRITE_LATENCY-1];

            end

        end

    end

    endgenerate

    // ========================================================================
    // READ PORT A
    // ========================================================================

    generate

    if(READ_LATENCY == 0)
    begin : READ_A_ZERO

        always @(posedge i_clka)
        begin

            if(i_ena && ~i_wea)
            begin

                o_douta <= corrected_douta;

            end

        end

    end

    else
    begin : READ_A_PIPE

        always @(posedge i_clka)
        begin

            rd_valida[0] <= i_ena & ~i_wea;

            rd_addra[0] <= i_addra;

            for(j=1;j<READ_LATENCY;j=j+1)
            begin

                rd_valida[j] <= rd_valida[j-1];

                rd_addra[j] <= rd_addra[j-1];

            end

            if(rd_valida[READ_LATENCY-1])
            begin

                o_douta <= corrected_douta;

            end

        end

    end

    endgenerate

    // ========================================================================
    // WRITE PORT B
    // ========================================================================

    generate

    if(WRITE_LATENCY == 0)
    begin : WRITE_B_ZERO

        always @(posedge i_clkb)
        begin

            if(i_enb &&
               i_web &&
               ((i_addra != i_addrb) ||
               (i_wea == 0 || i_ena == 0)))
            begin

                mem[i_addrb] <= encoded_dinb;

            end

        end

    end

    else
    begin : WRITE_B_PIPE

        always @(posedge i_clkb)
        begin

            wr_addrb[0] <= i_addrb;
            wr_dinb [0] <= encoded_dinb;
            wr_enb  [0] <= i_enb;

            wr_web[0] <=
                (i_addra != i_addrb) ?
                    i_web :
                    (i_wea == 0 || i_ena == 0) ?
                        i_web :
                        1'b0;

            for(k=1;k<WRITE_LATENCY;k=k+1)
            begin

                wr_addrb[k] <= wr_addrb[k-1];
                wr_dinb [k] <= wr_dinb [k-1];
                wr_enb  [k] <= wr_enb  [k-1];
                wr_web  [k] <= wr_web  [k-1];

            end

            if(wr_enb[WRITE_LATENCY-1] &&
               wr_web[WRITE_LATENCY-1])

            begin

                mem[wr_addrb[WRITE_LATENCY-1]]
                    <= wr_dinb[WRITE_LATENCY-1];

            end

        end

    end

    endgenerate

    // ========================================================================
    // READ PORT B
    // ========================================================================

    generate

    if(READ_LATENCY == 0)
    begin : READ_B_ZERO

        always @(posedge i_clkb)
        begin

            if(i_enb && ~i_web)
            begin

                o_doutb <= corrected_doutb;

            end

        end

    end

    else
    begin : READ_B_PIPE

        always @(posedge i_clkb)
        begin

            rd_validb[0] <= i_enb & ~i_web;

            rd_addrb[0] <= i_addrb;

            for(l=1;l<READ_LATENCY;l=l+1)
            begin

                rd_validb[l] <= rd_validb[l-1];

                rd_addrb[l] <= rd_addrb[l-1];

            end

            if(rd_validb[READ_LATENCY-1])
            begin

                o_doutb <= corrected_doutb;

            end

        end

    end

    endgenerate

    // ========================================================================
    // MEMORY READ DATA
    // ========================================================================

    assign mem_douta =
        (READ_LATENCY == 0) ?
        mem[i_addra] :
        mem[rd_addra[READ_LATENCY-1]];

    assign mem_doutb =
        (READ_LATENCY == 0) ?
        mem[i_addrb] :
        mem[rd_addrb[READ_LATENCY-1]];

    // ========================================================================
    // OUTPUT HAMMING DECODER : PORT A
    // ========================================================================

    hamming_decoder #(
        .DATA_WIDTH(DATA_WIDTH)
    ) dec_a (

        .i_encoded(mem_douta),
        .o_data(corrected_douta)
        

    );

    // ========================================================================
    // OUTPUT HAMMING DECODER : PORT B
    // ========================================================================

    hamming_decoder #(
        .DATA_WIDTH(DATA_WIDTH)
    ) dec_b (

        .i_encoded(mem_doutb),
        .o_data(corrected_doutb)
        

    );

endmodule
