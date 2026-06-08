// ============================================================================
// TRANSACTION  -  no class parameters (avoids Questa vopt-2064)
// ============================================================================
class transaction;

    localparam TOTAL_ADDR_WIDTH = 5;
    localparam DATA_WIDTH       = 8;

    // -------------------------------------------------------------------------
    // PORT A
    // -------------------------------------------------------------------------
    rand  bit                        ena;
    rand  bit                        wea;
    randc bit [TOTAL_ADDR_WIDTH-1:0] addra;
    randc bit [DATA_WIDTH-1:0]       dina;
          bit [DATA_WIDTH-1:0]       douta;

    // -------------------------------------------------------------------------
    // PORT B
    // -------------------------------------------------------------------------
    rand  bit                        enb;
    rand  bit                        web;
    randc bit [TOTAL_ADDR_WIDTH-1:0] addrb;
    randc bit [DATA_WIDTH-1:0]       dinb;
          bit [DATA_WIDTH-1:0]       doutb;

    // -------------------------------------------------------------------------
    // CONSTRAINTS  -  both ports always enabled
    // -------------------------------------------------------------------------
    constraint c_enable { ena == 1; enb == 1; }

    // -------------------------------------------------------------------------
    // DEEP COPY
    // -------------------------------------------------------------------------
    function transaction copy();
        transaction t = new();
        t.ena   = this.ena;   t.wea   = this.wea;
        t.addra = this.addra; t.dina  = this.dina;
        t.douta = this.douta;
        t.enb   = this.enb;   t.web   = this.web;
        t.addrb = this.addrb; t.dinb  = this.dinb;
        t.doutb = this.doutb;
        return t;
    endfunction

    // -------------------------------------------------------------------------
    // DISPLAY
    // -------------------------------------------------------------------------
    function void display(string tag);
        $display("\n==================================================");
        $display("[%s] TIME=%0t", tag, $time);
        $display("PORT_A: ENA=%0b WEA=%0b ADDRA=0x%0h DINA=0x%0h DOUTA=0x%0h",
                  ena, wea, addra, dina, douta);
        $display("PORT_B: ENB=%0b WEB=%0b ADDRB=0x%0h DINB=0x%0h DOUTB=0x%0h",
                  enb, web, addrb, dinb, doutb);
        $display("==================================================\n");
    endfunction

endclass
