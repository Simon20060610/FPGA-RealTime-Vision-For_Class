`timescale 1ns/1ns 
module cfg_tb();

    reg             clk         ;
    reg             rst_n       ;
    wire            cfg_done    ;

    cfg_top     inst_cfg_top( 
        .clk         (clk     ),
        .rst_n       (rst_n   ),
        .cfg_done    (cfg_done),
        .pwdn        (),
        .resetb      (),
        .scl         (),
        .sda         () 
    );

    always #10 clk = ~clk;
    defparam inst_cfg_top.inst_cfg_ctrl.TIME_26MS = 1000;

    initial begin 
        clk = 0;
        rst_n = 0;
        #60;
        rst_n = 1;
        wait(cfg_done);
        #100;
        $stop;
    end

endmodule 