/* 合併 /Public/Sandy/kd/file/kd_clean_sas_1mb_part001..016.csv
   並輸出到 /Public/Sandy/kd/kd_all.csv */
options validvarname=v7;

%let in_folder=/Public/Sandy/kd/file;
%let out_folder=/Public/Sandy/kd;
%let prefix=kd_clean_sas_1mb_part;   /* 不含序號與副檔名 */
%let start=1;
%let stop=16;

/* 清掉舊的暫存表 */
proc datasets lib=work nolist; delete kd_part_: kd_all; quit;

/* 逐檔匯入（存在才讀）*/
%macro import_parts;
%do i=&start %to &stop;
  %let p=%sysfunc(putn(&i.,z3.));
  filename f filesrvc folderpath="&in_folder" filename="&prefix.&p..csv";
  %if %sysfunc(fexist(f)) %then %do;
    proc import datafile=f out=work.kd_part_&p dbms=csv replace;
      getnames=yes; guessingrows=max;
    run;
  %end;
  %else %do;
    %put WARNING: 檔案不存在 -> &in_folder/&prefix.&p..csv;
  %end;
  filename f clear;
%end;
%mend;
%import_parts;

/* 合併為一張表 */
data work.kd_all;
  set work.kd_part_: ;
run;

/* 匯出到 SAS Content 指定資料夾 */
filename out filesrvc folderpath="&out_folder" filename="kd_all.csv";
proc export data=work.kd_all outfile=out dbms=csv replace;
  putnames=yes;
run;
filename out clear;

/* 簡單回報 */
proc sql;
  select count(*) as rows format=comma20. from work.kd_all;
quit;
