# cleaned

```mermaid
flowchart TB
  A[讀入 kd_all] --> B[依 create_date 排序]
  B --> C[清理哨兵與不合理值: CP=6553.x; 壓/流小於0; 溫度小於-10C; pH不在0-14]
  C --> D[建立固定步長10秒的時間格 t10]
  D --> E[每10秒聚合: 連續量=median; TopWater=max; Frequency=max]
  E --> F[LOCF 前向補值: 最長30秒; 逾時不補 並記 imputed_cnt]
  F --> G[處理完成]

  %% 輸出檔（虛線）
  G -.-> O1[kd_10s_raw.csv：10秒格；僅聚合；未補值]
  G -.-> O2[kd_10s.csv：10秒格；聚合+前向補值]
  G -.-> O3[qa_summary.csv：各欄位統計與異常標記]
  G -.-> O4[dropped_vars.csv：剔除的無資訊欄位名單]
```
---
# Step 3：單變數即時監測（Shewhart / EWMA / CUSUM / 分位數）

```mermaid
flowchart TB
  A[讀入 kd_10s.csv 或 work.kd10] --> B[補齊操作模式<br/>TopWater_bin / shift / TCW_bin]
  B --> C[蒐集監測欄位（六大前綴）]
  C --> D[各(變數 x 模式)計算基線<br/>median / robust_sigma(IQR/1.349) / q0_5, q1, q99, q99_5]
  D --> E1[Shewhart 3sigma<br/>去彈跳 + warmup]
  D --> E2[EWMA lambda=0.2<br/>去彈跳 + warmup]
  D --> E3[CUSUM k=0.5*sigma, h=多倍sigma<br/>去彈跳 + warmup]
  D --> E4[分位數告警 q1/q99, q0_5/q99_5<br/>去彈跳 + warmup]
  E1 --> F[彙總 alert_all]
  E2 --> F
  E3 --> F
  E4 --> F

  %% 輸出（虛線）
  F -.-> O1[baseline_step3.csv]
  F -.-> O2[alert_shewhart.csv]
  F -.-> O3[alert_ewma.csv]
  F -.-> O4[alert_cusum.csv]
  F -.-> O5[alert_quantile.csv]
  F -.-> O6[alert_all.csv]

```





