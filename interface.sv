interface inf #(
    parameter TOTAL_ADDR_WIDTH = 5,
    parameter DATA_WIDTH       = 8,
    parameter WRITE_LATENCY    = 2,
    parameter READ_LATENCY     = 2
)(
    input clka,
    input clkb
);

    // ============================================================
    // PORT A
    // ============================================================

    logic [TOTAL_ADDR_WIDTH-1:0] addra;
    logic [DATA_WIDTH-1:0]       dina;
    logic                        ena;
    logic                        wea;
    logic [DATA_WIDTH-1:0]       douta;

    // ============================================================
    // PORT B
    // ============================================================

    logic [TOTAL_ADDR_WIDTH-1:0] addrb;
    logic [DATA_WIDTH-1:0]       dinb;
    logic                        enb;
    logic                        web;
    logic [DATA_WIDTH-1:0]       doutb;

    // ============================================================
    // FUNCTIONAL COVERAGE : PORT A
    // ============================================================

    covergroup cg_portA with function sample();

        cp_addra : coverpoint addra {
            bins all_addra[] =
                {[0:(2**TOTAL_ADDR_WIDTH)-1]};
        }

        cp_ena : coverpoint ena {
            bins OFF = {0};
            bins ON  = {1};
        }

        cp_wea : coverpoint wea {
            bins READ  = {0};
            bins WRITE = {1};
        }

        // DATA BINS (each value separate)
        cp_dina : coverpoint dina {
            bins all_dina[] =
                {[0:DATA_WIDTH-1]};
        }

        cross_addr_rw :
            cross cp_addra, cp_wea;

        cross_en_rw :
            cross cp_ena, cp_wea;

    endgroup

    // ============================================================
    // FUNCTIONAL COVERAGE : PORT B
    // ============================================================

    covergroup cg_portB with function sample();

        cp_addrb : coverpoint addrb {
            bins all_addrb[] =
                {[0:(2**TOTAL_ADDR_WIDTH)-1]};
        }

        cp_enb : coverpoint enb {
            bins OFF = {0};
            bins ON  = {1};
        }

        cp_web : coverpoint web {
            bins READ  = {0};
            bins WRITE = {1};
        }

        // DATA BINS (each value separate)
        cp_dinb : coverpoint dinb {
            bins all_dinb[] =
                {[0:DATA_WIDTH-1]};
        }

        cross_addr_rw :
            cross cp_addrb, cp_web;

        cross_en_rw :
            cross cp_enb, cp_web;

    endgroup

    // ============================================================
    // COLLISION COVERAGE
    // ============================================================

    covergroup cg_collision with function sample();

        cp_same_addr :
            coverpoint (addra == addrb) {
            bins SAME = {1};
            bins DIFF = {0};
        }

        cp_wea : coverpoint wea {
            bins READ  = {0};
            bins WRITE = {1};
        }

        cp_web : coverpoint web {
            bins READ  = {0};
            bins WRITE = {1};
        }

        collision_cross :
            cross cp_same_addr,
                  cp_wea,
                  cp_web;

    endgroup

    // ============================================================
    // DUAL PORT ENABLE COVERAGE
    // ============================================================

    covergroup cg_dual with function sample();

        cp_ena : coverpoint ena {
            bins OFF = {0};
            bins ON  = {1};
        }

        cp_enb : coverpoint enb {
            bins OFF = {0};
            bins ON  = {1};
        }

        dual_cross :
            cross cp_ena, cp_enb;

    endgroup

    // ============================================================
    // ECC / OUTPUT COVERAGE
    // ============================================================
/*
    covergroup cg_ecc with function sample(
        logic [DATA_WIDTH-1:0] dout
    );

        // OUTPUT BINS (each value separate)
        cp_dout : coverpoint dout {
            bins all_dout[] =
                {[0:(2**DATA_WIDTH)-1]};
        }

    endgroup
*/
    // ============================================================
    // CONSTRUCT COVERGROUPS
    // ============================================================

    cg_portA     covA;
    cg_portB     covB;
    cg_collision covC;
    cg_dual      covD;
  //  cg_ecc       eccA;
 //   cg_ecc       eccB;

    initial begin
        covA = new();
        covB = new();
        covC = new();
        covD = new();
    //    eccA = new();
    //   eccB = new();
    end

    // ============================================================
    // MANUAL SAMPLING
    // ============================================================

    always @(posedge clka) begin
        covA.sample();
        covC.sample();
        covD.sample();
    //    eccA.sample(douta);
    end

    always @(posedge clkb) begin
        covB.sample();
      //  eccB.sample(doutb);
    end

endinterface
