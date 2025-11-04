/* ====== RF Pipeline（方案 B：sleep_test 內集中）====== */
options validvarname=v7;  /* 讓欄位名以底線形式自動化（Sleep Duration → Sleep_Duration） */

/* ★ 你的 CSV 路徑（SAS Drive） */
%let content_path=/Public/Sandy/sleep_test/rawdata_fold1.csv;

%global __folder __file;
/* 解析 folder / file 供 FILESRVC 使用 */
data _null_;
  length cp $512 file $256 folder $480;
  cp = symget('content_path');
  if missing(strip(cp)) then cp = '/Public/Sandy/sleep_test/rawdata_fold1.csv';
  file   = scan(cp, -1, '/');
  folder = substr(cp, 1, length(cp)-length(file)-1);
  if missing(folder) then folder = '/';
  call symputx('__file',   file);
  call symputx('__folder', folder);
run;

/* 狀態檔：寫到「同資料夾」sleep_test（方案 B 的關鍵） */
filename __st filesrvc folderpath="&__folder" filename="rf_status.json";

/* 小綠燈狀態輸出（寫一行 JSON） */
%macro _emit(stepId, idx, label, percent, outputs);
data _null_;
  length step $32 lab $300 outs $2000 jouts $3000 json $4000 item $200;
  length idxc $40 pc $40;
  step = symget('stepId');  lab  = symget('label');
  outs = symget('outputs'); idxc = symget('idx'); pc = symget('percent');
  if missing(strip(pc)) then pc='0';
  jouts='';
  if not missing(strip(outs)) then do i=1 by 1 while(scan(outs,i,' ') ne '');
    item = scan(outs,i,' ');
    if not missing(jouts) then jouts = catx(',', jouts, cats('"', trim(item), '"'));
    else jouts = cats('"', trim(item), '"');
  end;
  json = cats(
    '{"step":"', strip(step), '",',
    '"idx":',    strip(idxc), ',',
    '"label":"', strip(lab),  '",',
    '"percent":',strip(pc),   ',',
    '"fileName":"', strip(symget('__file')),   '",',
    '"folderPath":"', strip(symget('__folder')),'",',
    '"outputs":[', jouts, '],',
    '"ts":"', put(datetime(), e8601dt.), '"}'
  );
  file __st; put json;
run;
%mend;

/* ====== Pipeline ====== */
ods html5;

/* 0. 初始化 */
%_emit(init,0,初始化,5,);

/* 1) 啟動 CAS / 指派 caslib */
cas; caslib _all_ assign;

/* 2) 讀 CSV（SAS Content）→ WORK → CAS */
filename in filesrvc folderpath="&__folder" filename="&__file";
proc import datafile=in out=work.__raw dbms=csv replace;
  guessingrows=max; getnames=yes;
run;
filename in clear;

proc casutil;
  droptable incaslib="casuser" casdata="rawdata_src" quiet;
  load data=work.__raw outcaslib="casuser" casout="rawdata_src" replace;
quit;

%_emit(import,1,讀取CSV,20,WORK.__RAW CASUSER.RAWDATA_SRC);

/* 3) 清理：刪 fold；兩欄補中位數 */
data casuser.__base; set casuser.rawdata_src(drop=fold); run;

proc means data=casuser.__base noprint;
  var Sleep_Duration Quality_of_Sleep;
  output out=work.__med median=med_sleep med_qos;
run;

data casuser.__clean;
  if _n_=1 then set work.__med;
  set casuser.__base;
  if missing(Sleep_Duration)   then Sleep_Duration   = med_sleep;
  if missing(Quality_of_Sleep) then Quality_of_Sleep = med_qos;
  drop med_sleep med_qos;
run;

%_emit(clean,3,資料清理與補值,50,CASUSER.__CLEAN);

/* 4) 切 8/2（固定種子） */
data casuser.__part;
  set casuser.__clean;
  call streaminit(12345);
  PART = ifc(rand('uniform')<0.8,'TRAIN','TEST');
run;

%_emit(split,4,切分8/2,65,CASUSER.__PART);

/* 5) 訓練 RF（decisionTree → ASTORE）*/
proc cas;
  loadactionset "decisionTree";
  loadactionset "astore";

  table.dropTable / caslib="casuser" name="rf_astore"      quiet=TRUE;
  table.dropTable / caslib="casuser" name="__scored_train" quiet=TRUE;
  table.dropTable / caslib="casuser" name="__scored_test"  quiet=TRUE;

  decisionTree.forestTrain /
    table   ={caslib="casuser", name="__part", where='PART="TRAIN"'}
    target  ="Sleep_Disorder"
    inputs  ={"Age","Sleep_Duration","Quality_of_Sleep",
              "Physical_Activity_Level","Stress_Level",
              "Heart_Rate","Daily_Steps"}
    nominals={"Sleep_Disorder"}
    saveState={caslib="casuser", name="rf_astore", replace=TRUE};
quit;

%_emit(train,5,建模RF,80,CASUSER.RF_ASTORE);

/* 6) 打分（Train / Test） */
proc cas;
  loadactionset "astore";
  astore.score /
    table ={caslib="casuser", name="__part", where='PART="TRAIN"'}
    rstore={caslib="casuser", name="rf_astore"}
    out   ={caslib="casuser", name="__scored_train", replace=TRUE};

  astore.score /
    table ={caslib="casuser", name="__part", where='PART="TEST"'}
    rstore={caslib="casuser", name="rf_astore"}
    out   ={caslib="casuser", name="__scored_test", replace=TRUE};
quit;

%_emit(score,6,打分完成,90,CASUSER.__SCORED_TRAIN CASUSER.__SCORED_TEST);

/* 7) 評估（SAS Studio 會看到報表；不影響前端進度） */
title "Training Accuracy";
data work.__acc_train; set casuser.__scored_train;
  correct=(upcase(I_Sleep_Disorder)=upcase(Sleep_Disorder));
run;
proc means data=work.__acc_train n mean; var correct; run;
title "Confusion - TRAIN";
proc freq data=work.__acc_train; tables Sleep_Disorder*I_Sleep_Disorder / norow nocol nopercent; run;

title "Test Accuracy";
data work.__acc_test; set casuser.__scored_test;
  correct=(upcase(I_Sleep_Disorder)=upcase(Sleep_Disorder));
run;
proc means data=work.__acc_test n mean; var correct; run;
title "Confusion - TEST";
proc freq data=work.__acc_test; tables Sleep_Disorder*I_Sleep_Disorder / norow nocol nopercent; run;
title;

%_emit(done,7,完成,100,ACCURACY_REPORT);

ods html5 close;
filename __st clear;
