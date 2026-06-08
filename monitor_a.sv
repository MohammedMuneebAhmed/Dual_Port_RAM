// ============================================================================
// MONITOR A
// Samples Port A every posedge clka, #1 after the posedge so all DUT
// non-blocking assignments have settled.  Sends raw transaction to scoreboard.
// No latency logic here — the scoreboard owns all timing arithmetic.
// ============================================================================
class monitor_a;

    virtual inf            vinf;
    mailbox #(transaction) mona2scb;

    function new(
        mailbox #(transaction) mona2scb,
        virtual inf            vinf
    );
        this.mona2scb = mona2scb;
        this.vinf     = vinf;
    endfunction

    task run();
        transaction tr;
        forever begin
            @(posedge vinf.clka);
            #1; // past NBA region — all DUT registers settled

            if (vinf.ena) begin
                tr        = new();
                tr.ena    = vinf.ena;
                tr.wea    = vinf.wea;
                tr.addra  = vinf.addra;
                tr.dina   = vinf.dina;
                tr.douta  = vinf.douta;
                mona2scb.put(tr);
                tr.display("MON_A");
            end
        end
    endtask

endclass
