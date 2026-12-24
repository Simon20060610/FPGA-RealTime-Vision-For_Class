module cfg_top(
    input               clk     ,     
    input               rst_n   ,    
    output              pwdn    ,   
    output              resetb  ,
    output              scl     ,
    inout               sda     ,

    output              cfg_done 
);

    wire                start_en    ;
    wire        [3:0]   cmd         ;
    wire        [7:0]   wr_data     ;
    wire                trans_done  ;

    wire                sda_in      ;
    wire                sda_out     ;
    wire                sda_out_en  ;

    assign sda_in = sda;
    assign sda = sda_out_en ? sda_out :1'bz;
    
    assign pwdn = 0;
    assign resetb = 1;

    cfg_ctrl u_cfg_ctrl(
        .clk        (clk        ),
        .rst_n      (rst_n      ),
        .start_en   (start_en   ),
        .cmd        (cmd        ),
        .wr_data    (wr_data    ),
        .trans_done (trans_done ),
        .cfg_done   (cfg_done   )
    );
    
    iic_intf u_iic_intf(
        .clk        (clk        ),
        .rst_n      (rst_n      ),
        .start_en   (start_en   ),
        .cmd        (cmd        ),
        .wr_data    (wr_data    ),
        .rd_data    (           ),
        .trans_done (trans_done ),
        .slave_ack  (           ),
        .scl        (scl        ),
        .sda_in     (sda_in     ),
        .sda_out    (sda_out    ),
        .sda_out_en (sda_out_en )
    );
    


endmodule