from pathlib import Path

cfg_path=Path.cwd()/'sascfg_personal.py'
cfg_text="""
SAS_config_names=['httpsviya']
httpsviya={
    'authcode':True,
    'url':'https://hack-3cs4wpmqhi.engage.sas.com',
    'context':'SAS Studio compute context',
    # 如果遇到公司憑證造成SSL問題，可改成提供CA路徑或暫時設False：
    # 'verify': r'C:\\path\\corp-ca.crt'  #或 'verify':False(不建議長期使用)
    'options':['-fullstimer']
}
"""
cfg_path.write_text(cfg_text,encoding='utf-8')
print('寫入完成：',cfg_path)
