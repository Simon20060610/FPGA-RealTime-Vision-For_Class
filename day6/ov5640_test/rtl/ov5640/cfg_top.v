module cfg_top(
    input                   clk         ,
    input                   rst_n       ,
    output                  cfg_done    ,  //摄像头配置完成 
    //ov5640
    output                  pwdn        ,
    output                  resetb      ,
    output                  scl         ,   
    inout                   sda             
);

    //cfg_ctrl
    wire            trans_done      ;
    wire            start_en        ;
    wire  [3:0]     cmd             ;
    wire  [7:0]     wr_data         ;
    //iit_intf
    wire            sda_in          ;
    wire            sda_out         ;
    wire            sda_out_en      ;

    assign sda_in = sda;        //输入的时候 存入到sda_in里面 
    assign sda = sda_out_en ? sda_out : 1'bz;       //en有效输出out 无效输出高阻态(不控制总线)
    
    assign pwdn = 0;        //没有掉电
    assign resetb = 1;      //没有复位

    cfg_ctrl            inst_cfg_ctrl( 
        .clk            (clk        ),
        .rst_n          (rst_n      ),
        .trans_done     (trans_done ),
        .start_en       (start_en   ),
        .cmd            (cmd        ),
        .wr_data        (wr_data    ),
        .cfg_done       (cfg_done   )
    );

    iic_intf            inst_iic_intf( 
        .clk            (clk         ),
        .rst_n          (rst_n       ),
        .start_en       (start_en    ),
        .cmd            (cmd         ),
        .wr_data        (wr_data     ),
        .rd_data        (            ),
        .trans_done     (trans_done  ),
        .slave_ack      (            ),
        .scl            (scl         ),
        .sda_in         (sda_in      ),
        .sda_out        (sda_out     ),
        .sda_out_en     (sda_out_en  )
    );

endmodule 