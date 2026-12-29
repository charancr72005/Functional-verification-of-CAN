class can_transaction;
  rand bit id[];
  rand bit ide;
  rand bit rtr;
  rand bit [3:0]dlc;
  rand bit [63:0]data;
  constraint dlc_range{ 
    dlc inside{[0:8]};
                      }
  constraint id_range{
    if(ide==0){
      id.size()==11;
      }
      else{
        id.size()==29;
      }
  }
  constraint rtr_case{
    if(rtr==1){
      data==0;
    }
  }
      
  function void display();
    $display("========== CAN TRANSACTION ==========");
    $display("IDE  : %0b", ide);
    $display("RTR  : %0b", rtr);
    $display("DLC  : %0d", dlc);
    $display("DATA : 0x%016h", data);
    $display("ID   : %p", id);
    $display("=====================================");
endfunction
  function void ran();
    if(!this.randomize())begin
      $fatal(1,"Randomization failed");
    end
    display();
  endfunction
  
    
endclass