// ============================================================================
// DRIVER A
// Write/read counts match the generator's WRITE_COUNT / READ_COUNT exactly.
// The pipeline flush between phases ensures all writes are committed before
// any read is issued.
// ============================================================================
class driver_a;

    virtual inf            vinf;
    mailbox #(transaction) gen2drva;
    transaction            tr;

    // Must match generator::WRITE_COUNT and generator::READ_COUNT
    int write_count;
    int read_count;

    function new(
        mailbox #(transaction) gen2drva,
        virtual inf            vinf,
        int                    wc,
        int                    rc
    );
        this.gen2drva    = gen2drva;
        this.vinf        = vinf;
        this.write_count = wc;
        this.read_count  = rc;
    endfunction

    task run();

        // Idle defaults
        vinf.ena   <= 0; vinf.wea   <= 0;
        vinf.addra <= 0; vinf.dina  <= 0;

        // -------------------------------------------------------
        // WRITE PHASE
        // -------------------------------------------------------
        repeat(write_count) begin
            @(negedge vinf.clka);
            gen2drva.get(tr);
            vinf.ena   <= tr.ena;
            vinf.wea   <= tr.wea;
            vinf.addra <= tr.addra;
            vinf.dina  <= tr.dina;
            tr.display("DRV_A_WRITE");
        end

        // De-assert and flush write pipeline (using interface parameter)
        @(negedge vinf.clka);
        vinf.ena <= 0;
        vinf.wea <= 0;
        repeat(vinf.WRITE_LATENCY) @(posedge vinf.clka);

        // -------------------------------------------------------
        // READ PHASE
        // -------------------------------------------------------
        repeat(read_count) begin
            @(negedge vinf.clka);
            gen2drva.get(tr);
            vinf.ena   <= tr.ena;
            vinf.wea   <= tr.wea;
            vinf.addra <= tr.addra;
            vinf.dina  <= tr.dina;
            tr.display("DRV_A_READ");
        end

        @(negedge vinf.clka);
        vinf.ena <= 0;
        vinf.wea <= 0;

    endtask

endclass
