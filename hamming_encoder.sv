module hamming_encoder #(
    parameter DATA_WIDTH = 8,

    parameter PARITY_BITS = calc_parity_bits(DATA_WIDTH),

    parameter ECC_WIDTH = DATA_WIDTH + PARITY_BITS

)(
    input  [DATA_WIDTH-1:0] i_data,
    output [ECC_WIDTH-1:0]  o_encoded
);

    // ============================================================
    // FUNCTION
    // ============================================================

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

    // ============================================================
    // LOCALPARAMS
    // ============================================================

   // localparam PARITY_BITS = calc_parity_bits(DATA_WIDTH);

    //localparam ECC_WIDTH = DATA_WIDTH + PARITY_BITS;

    // ============================================================
    // INTERNALS
    // ============================================================

    reg [ECC_WIDTH-1:0] codeword;

    integer i,j;
    integer data_index;

    reg [PARITY_BITS-1:0] parity;

    // ============================================================
    // ENCODER LOGIC
    // ============================================================

    always @(*)
    begin

        codeword   = 0;
        parity     = 0;
        data_index = 0;

        // --------------------------------------------------------
        // PLACE DATA BITS
        // --------------------------------------------------------

        for(i=1;i<=ECC_WIDTH;i=i+1)
        begin

            if((i & (i-1)) != 0)
            begin
                codeword[i-1] = i_data[data_index];
                data_index = data_index + 1;
            end

        end

        // --------------------------------------------------------
        // PARITY GENERATION
        // --------------------------------------------------------

        for(i=0;i<PARITY_BITS;i=i+1)
        begin

            parity[i] = 0;

            for(j=1;j<=ECC_WIDTH;j=j+1)
            begin

                if(j & (1<<i))
                    parity[i] = parity[i] ^ codeword[j-1];

            end

        end

        // --------------------------------------------------------
        // INSERT PARITY BITS
        // --------------------------------------------------------

        for(i=0;i<PARITY_BITS;i=i+1)
        begin
            codeword[(1<<i)-1] = parity[i];
        end

    end

    assign o_encoded = codeword;

endmodule
