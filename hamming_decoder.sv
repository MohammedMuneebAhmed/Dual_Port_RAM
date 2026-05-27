// ================================================================
// PARAMETERIZED HAMMING DECODER
// ================================================================

module hamming_decoder #(
    parameter DATA_WIDTH = 8,

    parameter PARITY_BITS = calc_parity_bits(DATA_WIDTH),

    parameter ECC_WIDTH = DATA_WIDTH + PARITY_BITS
)(
    input  [ECC_WIDTH-1:0]  i_encoded,
    output [DATA_WIDTH-1:0] o_data
  //  output reg              o_error
);

    // ============================================================
    // FUNCTION : PARITY BIT CALCULATION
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
    // INTERNAL SIGNALS
    // ============================================================

    reg [ECC_WIDTH-1:0] corrected_data;

    reg [DATA_WIDTH-1:0] extracted_data;

    reg [PARITY_BITS-1:0] syndrome;

    integer i;
    integer j;

    integer data_index;

    // ============================================================
    // HAMMING DECODER LOGIC
    // ============================================================

    always @(*)
    begin

        // --------------------------------------------------------
        // INITIALIZE
        // --------------------------------------------------------

        corrected_data = i_encoded;

        syndrome       = 0;

        extracted_data = 0;

        //o_error        = 0;

        // --------------------------------------------------------
        // SYNDROME CALCULATION
        // --------------------------------------------------------

        for(i = 0; i < PARITY_BITS; i = i + 1)
        begin

            syndrome[i] = 0;

            for(j = 1; j <= ECC_WIDTH; j = j + 1)
            begin

                // Check participating bits

                if(j & (1 << i))
                    syndrome[i] =
                        syndrome[i] ^ corrected_data[j-1];

            end

        end

        // --------------------------------------------------------
        // ERROR CORRECTION
        // --------------------------------------------------------

        if(syndrome != 0)
        begin

            // Flip erroneous bit

            corrected_data[syndrome - 1] =
                ~corrected_data[syndrome - 1];

          //  o_error = 1'b1;

        end

        // --------------------------------------------------------
        // EXTRACT ORIGINAL DATA
        // --------------------------------------------------------

        data_index = 0;

        for(i = 1; i <= ECC_WIDTH; i = i + 1)
        begin

            // Skip parity locations
            // parity positions = powers of 2

            if((i & (i - 1)) != 0)
            begin

                extracted_data[data_index] =
                    corrected_data[i - 1];

                data_index = data_index + 1;

            end

        end

    end

    assign o_data = extracted_data;

endmodule
