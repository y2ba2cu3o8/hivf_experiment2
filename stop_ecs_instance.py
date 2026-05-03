#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
阿里云ECS实例停止工具（支持脚本调用）
用法: python3 /mnt/stop_ecs_instance.py
"""
import os
import sys
import json
import logging
import subprocess
from datetime import datetime
from typing import List

# ===================== 配置类 =====================
class Config:
    """配置文件类"""
    # 实例ID（请修改为你的实例ID）
    INSTANCE_ID = "i-j6cgji3f6y6kzy2c2580"
    
    # 地域配置
    REGION_ID = "cn-hongkong"
    ENDPOINT = f'ecs.{REGION_ID}.aliyuncs.com'
    
    # 日志文件路径
    LOG_FILE = "/mnt/stop_ecs_instance.log"
    
    # cryptography兼容版本
    CRYPTOGRAPHY_VERSION = "38.0.4"

# ===================== 环境修复 =====================
def fix_cryptography_environment():
    """修复cryptography库版本问题"""
    try:
        # 检查当前cryptography版本
        import cryptography
        print(f"当前cryptography版本: {cryptography.__version__}")
        
        # 如果是高版本，需要降级
        if cryptography.__version__ != Config.CRYPTOGRAPHY_VERSION:
            print(f"检测到不兼容版本 {cryptography.__version__}，降级到 {Config.CRYPTOGRAPHY_VERSION}...")
            
            # 卸载当前版本
            subprocess.run([sys.executable, "-m", "pip", "uninstall", "cryptography", "-y"], 
                         check=False, capture_output=True)
            
            # 安装指定版本
            result = subprocess.run([
                sys.executable, "-m", "pip", "install", 
                f"cryptography=={Config.CRYPTOGRAPHY_VERSION}"
            ], capture_output=True, text=True)
            
            if result.returncode == 0:
                print(f"✅ cryptography降级成功到 {Config.CRYPTOGRAPHY_VERSION}")
                # 重新加载模块
                import importlib
                importlib.invalidate_caches()
            else:
                print(f"❌ cryptography降级失败: {result.stderr}")
    except ImportError:
        print("cryptography库未安装，正在安装...")
        result = subprocess.run([
            sys.executable, "-m", "pip", "install", 
            f"cryptography=={Config.CRYPTOGRAPHY_VERSION}"
        ], capture_output=True, text=True)
        
        if result.returncode == 0:
            print(f"✅ cryptography安装成功，版本 {Config.CRYPTOGRAPHY_VERSION}")
        else:
            print(f"❌ cryptography安装失败: {result.stderr}")
            sys.exit(1)
    except Exception as e:
        print(f"检查cryptography时出错: {e}")

# ===================== 导入阿里云SDK（在修复环境后） =====================
def import_aliyun_sdk():
    """导入阿里云SDK依赖"""
    try:
        # 先修复环境
        fix_cryptography_environment()
        
        # 导入阿里云SDK
        from alibabacloud_ecs20140526.client import Client as Ecs20140526Client
        from alibabacloud_credentials.client import Client as CredentialClient
        from alibabacloud_tea_openapi import models as open_api_models
        from alibabacloud_ecs20140526 import models as ecs_20140526_models
        from alibabacloud_tea_util import models as util_models
        
        return (
            Ecs20140526Client, CredentialClient, open_api_models,
            ecs_20140526_models, util_models
        )
    except ImportError as e:
        print(f"导入阿里云SDK失败: {e}")
        print("正在尝试安装阿里云SDK...")
        
        # 安装必要的包
        packages = [
            "alibabacloud_ecs20140526",
            "alibabacloud_credentials",
            "alibabacloud_tea_openapi",
            "alibabacloud_tea_util"
        ]
        
        for package in packages:
            result = subprocess.run(
                [sys.executable, "-m", "pip", "install", package],
                capture_output=True, text=True
            )
            if result.returncode != 0:
                print(f"安装 {package} 失败: {result.stderr}")
        
        # 重新导入
        from alibabacloud_ecs20140526.client import Client as Ecs20140526Client
        from alibabacloud_credentials.client import Client as CredentialClient
        from alibabacloud_tea_openapi import models as open_api_models
        from alibabacloud_ecs20140526 import models as ecs_20140526_models
        from alibabacloud_tea_util import models as util_models
        
        return (
            Ecs20140526Client, CredentialClient, open_api_models,
            ecs_20140526_models, util_models
        )

# ===================== 日志初始化 =====================
def init_logger():
    """初始化日志：同时输出到控制台和日志文件"""
    logger = logging.getLogger("stop_ecs")
    logger.setLevel(logging.INFO)
    # 避免重复添加处理器
    if logger.handlers:
        return logger
    
    # 控制台处理器
    console_handler = logging.StreamHandler()
    console_handler.setLevel(logging.INFO)
    # 日志文件处理器
    file_handler = logging.FileHandler(Config.LOG_FILE, encoding="utf-8")
    file_handler.setLevel(logging.INFO)
    
    # 日志格式（带时间戳）
    formatter = logging.Formatter(
        '[%(asctime)s] [%(levelname)s] %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )
    console_handler.setFormatter(formatter)
    file_handler.setFormatter(formatter)
    
    logger.addHandler(console_handler)
    logger.addHandler(file_handler)
    return logger

logger = init_logger()

# ===================== 核心逻辑 =====================
class EcsStopTool:
    def __init__(self):
        # 导入SDK
        sdk_imports = import_aliyun_sdk()
        self.EcsClient, self.CredentialClient, self.open_api_models, \
        self.ecs_models, self.util_models = sdk_imports

    def create_client(self):
        """创建ECS客户端（自动读取AccessKey）"""
        try:
            credential = self.CredentialClient()
            config = self.open_api_models.Config(
                credential=credential,
                endpoint=Config.ENDPOINT
            )
            return self.EcsClient(config)
        except Exception as e:
            logger.error(f"创建ECS客户端失败：{str(e)}")
            sys.exit(2)

    def stop_instance(self, instance_id: str = None):
        """停止指定ID的ECS实例"""
        # 如果没有提供实例ID，使用配置中的默认值
        if instance_id is None:
            instance_id = Config.INSTANCE_ID
        
        logger.info(f"开始停止ECS实例：{instance_id}（地域：{Config.REGION_ID}）")
        
        client = self.create_client()
        # 构建停止实例请求
        stop_request = self.ecs_models.StopInstanceRequest(
            instance_id=instance_id,
            force_stop=True,          # 强制停止
            stopped_mode='StopCharging'  # 停止不计费
        )
        runtime = self.util_models.RuntimeOptions()

        try:
            # 调用停止实例API
            resp = client.stop_instance_with_options(stop_request, runtime)
            # 输出成功日志（JSON格式化）
            resp_json = json.dumps(resp.to_map(), default=str, indent=2)
            logger.info(f"实例[{instance_id}]停止成功！响应：{resp_json}")
            return True
        except Exception as error:
            # 输出错误日志
            error_msg = f"实例[{instance_id}]停止失败！"
            if hasattr(error, 'message'):
                error_msg += f"错误信息：{error.message}"
            if hasattr(error, 'data') and error.data and error.data.get("Recommend"):
                error_msg += f" 诊断建议：{error.data.get('Recommend')}"
            logger.error(error_msg)
            return False

# ===================== 入口函数 =====================
def main():
    """主函数"""
    print("=" * 50)
    print("阿里云ECS实例停止工具")
    print(f"实例ID: {Config.INSTANCE_ID}")
    print(f"地域: {Config.REGION_ID}")
    print("=" * 50)
    
    try:
        # 创建工具实例
        tool = EcsStopTool()
        
        # 执行停止操作
        success = tool.stop_instance()
        
        if success:
            print("✅ ECS实例停止成功！")
            sys.exit(0)
        else:
            print("❌ ECS实例停止失败！")
            sys.exit(1)
            
    except KeyboardInterrupt:
        print("\n⏹️ 用户中断操作")
        sys.exit(130)
    except Exception as e:
        print(f"❌ 程序执行异常: {e}")
        sys.exit(1)

if __name__ == '__main__':
    main()