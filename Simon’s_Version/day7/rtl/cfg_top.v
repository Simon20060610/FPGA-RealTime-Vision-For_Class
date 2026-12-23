module cfg_top(output [15:0] id,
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


    wire [7:0] rx,tx;
    wire [3:0] op;
    wire read_id;
    id_reader reader(clk,rst_n,cfg_done,trans_done,rx,read_id,op,tx,id);
    iic_intf u_iic_intf(
        .clk        (clk        ),
        .rst_n      (rst_n      ),
        .start_en(start_en || read_id),
        .cmd(read_id ? op : cmd),
        .wr_data(read_id ? tx : wr_data),
        .rd_data(rx),
        .trans_done (trans_done ),
        .slave_ack  (           ),
        .scl        (scl        ),
        .sda_in     (sda_in     ),
        .sda_out    (sda_out    ),
        .sda_out_en (sda_out_en )
    );



endmodule
