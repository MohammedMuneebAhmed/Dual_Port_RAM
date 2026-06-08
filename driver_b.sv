// ============================================================================
// DRIVER B  —  same structure as Driver A, Port B signals, clkb domain
// ============================================================================
class driver_b;

    virtual inf            vinf;
    mailbox #(transaction) gen2drvb;
    transaction            tr;

    int write_count;
    int read_count;

    function new(
        mailbox #(transaction) gen2drvb,
        virtual inf            vinf,
        int                    wc,
        int                    rc
    );
        this.gen2drvb    = gen2drvb;
        this.vinf        = vinf;
        this.write_count = wc;
        this.read_count  = rc;
    endfunction

    task run();

        vinf.enb   <= 0; vinf.web   <= 0;
        vinf.addrb <= 0; vinf.dinb  <= 0;

        // -------------------------------------------------------
        // WRITE PHASE
        // -------------------------------------------------------
        repeat(write_count) begin
            @(negedge vinf.clkb);
            gen2drvb.get(tr);
            vinf.enb   <= tr.enb;
            vinf.web   <= tr.web;
            vinf.addrb <= tr.addrb;
            vinf.dinb  <= tr.dinb;
            tr.display("DRV_B_WRITE");
        end

        // De-assert and flush write pipeline
        @(negedge vinf.clkb);
        vinf.enb <= 0;
        vinf.web <= 0;
        repeat(vinf.WRITE_LATENCY) @(posedge vinf.clkb);

        // -------------------------------------------------------
        // READ PHASE
        // -------------------------------------------------------
        repeat(read_count) begin
            @(negedge vinf.clkb);
            gen2drvb.get(tr);
            vinf.enb   <= tr.enb;
            vinf.web   <= tr.web;
            vinf.addrb <= tr.addrb;
            vinf.dinb  <= tr.dinb;
            tr.display("DRV_B_READ");
        end

        @(negedge vinf.clkb);
        vinf.enb <= 0;
        vinf.web <= 0;

    endtask

endclass
