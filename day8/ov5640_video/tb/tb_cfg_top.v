`timescale 1ns/1ns
module tb_cfg_top();

    reg             clk         ;
    reg             rst_n       ;
    wire            cfg_done    ;

    cfg_top u_cfg_top(
        .clk      (clk      ),
        .rst_n    (rst_n    ),
        .pwdn     (),
        .resetb   (),
        .scl      (),
        .sda      (),
        .cfg_done (cfg_done )
    );

    parameter cycle = 20;
    always #(cycle/2) clk = ~clk;

    initial begin
        clk = 0;
        rst_n = 0;
        #(cycle * 3);
        rst_n = 1;
        wait(cfg_done);
        # 200;
        $stop(2);
    end


endmodule