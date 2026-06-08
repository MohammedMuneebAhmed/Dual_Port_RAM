// ============================================================================
// MONITOR B  —  same thin approach as Monitor A, clkb domain
// ============================================================================
class monitor_b;

    virtual inf            vinf;
    mailbox #(transaction) monb2scb;

    function new(
        mailbox #(transaction) monb2scb,
        virtual inf            vinf
    );
        this.monb2scb = monb2scb;
        this.vinf     = vinf;
    endfunction

    task run();
        transaction tr;
        forever begin
            @(posedge vinf.clkb);
            #1; // past NBA region

            if (vinf.enb) begin
                tr        = new();
                tr.enb    = vinf.enb;
                tr.web    = vinf.web;
                tr.addrb  = vinf.addrb;
                tr.dinb   = vinf.dinb;
                tr.doutb  = vinf.doutb;
                monb2scb.put(tr);
                tr.display("MON_B");
            end
        end
    endtask

endclass
