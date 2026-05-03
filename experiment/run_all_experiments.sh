#!/bin/bash

# 实验控制脚本
# 用于依次执行SIFT、GIST、BIGANN、DEEP实验
# 作者: AI Assistant
# 日期: $(date)

# ==================== 配置区域 ====================

# 实验脚本目录
EXPERIMENT_DIR="/mnt/experiment"

# 实验脚本文件列表（按执行顺序排列）
EXPERIMENT_SCRIPTS=(
    "sift_experiment.sh"
    "gist_experiment.sh" 
    "bigann_experiment.sh"
    "deep_experiment.sh"
)

# 实验名称列表（用于日志输出）
EXPERIMENT_NAMES=(
    "SIFT"
    "GIST"
    "BIGANN"
    "DEEP"
)

# 日志目录
LOG_DIR="/mnt/experiment/logs"
CONTROL_LOG="${LOG_DIR}/experiment_control.log"

# 超时设置（秒，0表示不超时）
TIMEOUT=0

# ==================== 函数定义 ====================

# 创建日志目录
create_log_directories() {
    echo "创建日志目录: ${LOG_DIR}"
    mkdir -p "${LOG_DIR}"
    if [ $? -ne 0 ]; then
        echo "错误: 无法创建日志目录 ${LOG_DIR}"
        exit 1
    fi
}

# 记录实验开始
log_experiment_start() {
    local exp_name="$1"
    local script_name="$2"
    local start_time="$3"
    
    echo "==========================================" >> "${CONTROL_LOG}"
    echo "实验名称: ${exp_name}" >> "${CONTROL_LOG}"
    echo "脚本文件: ${script_name}" >> "${CONTROL_LOG}"
    echo "开始时间: ${start_time}" >> "${CONTROL_LOG}"
    echo "状态: 开始执行" >> "${CONTROL_LOG}"
    echo "==========================================" >> "${CONTROL_LOG}"
}

# 记录实验结束
log_experiment_end() {
    local exp_name="$1"
    local script_name="$2"
    local end_time="$3"
    local exit_code="$4"
    local duration="$5"
    
    echo "==========================================" >> "${CONTROL_LOG}"
    echo "实验名称: ${exp_name}" >> "${CONTROL_LOG}"
    echo "脚本文件: ${script_name}" >> "${CONTROL_LOG}"
    echo "结束时间: ${end_time}" >> "${CONTROL_LOG}"
    echo "退出码: ${exit_code}" >> "${CONTROL_LOG}"
    echo "耗时: ${duration} 秒" >> "${CONTROL_LOG}"
    
    if [ ${exit_code} -eq 0 ]; then
        echo "状态: 成功完成" >> "${CONTROL_LOG}"
    else
        echo "状态: 失败" >> "${CONTROL_LOG}"
    fi
    echo "==========================================" >> "${CONTROL_LOG}"
    echo "" >> "${CONTROL_LOG}"
}

# 检查脚本是否存在
check_script_exists() {
    local script_path="$1"
    local script_name="$2"
    
    if [ ! -f "${script_path}" ]; then
        echo "错误: 脚本文件 ${script_name} 不存在于 ${EXPERIMENT_DIR}"
        echo "请确保脚本文件位于正确的位置"
        return 1
    fi
    
    if [ ! -x "${script_path}" ]; then
        echo "警告: 脚本文件 ${script_name} 没有执行权限，正在添加执行权限..."
        chmod +x "${script_path}"
        if [ $? -ne 0 ]; then
            echo "错误: 无法添加执行权限"
            return 1
        fi
    fi
    
    return 0
}

# 执行单个实验
execute_experiment() {
    local script_name="$1"
    local exp_name="$2"
    local script_index="$3"
    local total_scripts="$4"
    
    local script_path="${EXPERIMENT_DIR}/${script_name}"
    
    echo ""
    echo "=========================================="
    echo "执行实验: ${exp_name} (${script_index}/${total_scripts})"
    echo "脚本: ${script_name}"
    echo "开始时间: $(date)"
    echo "=========================================="
    
    # 检查脚本是否存在
    check_script_exists "${script_path}" "${script_name}"
    if [ $? -ne 0 ]; then
        return 1
    fi
    
    # 记录开始时间
    local start_time=$(date "+%Y-%m-%d %H:%M:%S")
    local start_seconds=$(date +%s)
    
    # 记录到控制日志
    log_experiment_start "${exp_name}" "${script_name}" "${start_time}"
    
    # 执行脚本
    echo "切换到脚本目录: ${EXPERIMENT_DIR}"
    cd "${EXPERIMENT_DIR}" || {
        echo "错误: 无法切换到目录 ${EXPERIMENT_DIR}"
        return 1
    }
    
    echo "开始执行脚本..."
    echo ""
    
    # 根据超时设置执行脚本
    local exit_code=0
    if [ ${TIMEOUT} -gt 0 ]; then
        timeout ${TIMEOUT} ./"${script_name}"
        exit_code=$?
        
        # 检查是否超时
        if [ ${exit_code} -eq 124 ]; then
            echo "警告: 实验 ${exp_name} 执行超时 (${TIMEOUT} 秒)"
        fi
    else
        ./"${script_name}"
        exit_code=$?
    fi
    
    # 记录结束时间
    local end_time=$(date "+%Y-%m-%d %H:%M:%S")
    local end_seconds=$(date +%s)
    local duration=$((end_seconds - start_seconds))
    
    # 记录到控制日志
    log_experiment_end "${exp_name}" "${script_name}" "${end_time}" "${exit_code}" "${duration}"
    
    echo ""
    echo "=========================================="
    echo "实验完成: ${exp_name}"
    echo "结束时间: $(date)"
    echo "耗时: ${duration} 秒"
    echo "退出码: ${exit_code}"
    
    if [ ${exit_code} -eq 0 ]; then
        echo "状态: 成功"
    else
        echo "状态: 失败"
    fi
    echo "=========================================="
    
    return ${exit_code}
}

# 显示实验摘要
show_summary() {
    local total_scripts="$1"
    local successful_scripts="$2"
    local failed_scripts="$3"
    local total_duration="$4"
    
    echo ""
    echo "=========================================="
    echo "实验执行摘要"
    echo "=========================================="
    echo "总实验数: ${total_scripts}"
    echo "成功: ${successful_scripts}"
    echo "失败: ${failed_scripts}"
    echo "总耗时: ${total_duration} 秒"
    echo ""
    echo "详细日志: ${CONTROL_LOG}"
    echo "=========================================="
    
    # 记录摘要到控制日志
    echo "" >> "${CONTROL_LOG}"
    echo "==========================================" >> "${CONTROL_LOG}"
    echo "实验执行摘要" >> "${CONTROL_LOG}"
    echo "==========================================" >> "${CONTROL_LOG}"
    echo "总实验数: ${total_scripts}" >> "${CONTROL_LOG}"
    echo "成功: ${successful_scripts}" >> "${CONTROL_LOG}"
    echo "失败: ${failed_scripts}" >> "${CONTROL_LOG}"
    echo "总耗时: ${total_duration} 秒" >> "${CONTROL_LOG}"
    echo "控制脚本开始时间: $(date -d @${SCRIPT_START} '+%Y-%m-%d %H:%M:%S')" >> "${CONTROL_LOG}"
    echo "控制脚本结束时间: $(date -d @${SCRIPT_END} '+%Y-%m-%d %H:%M:%S')" >> "${CONTROL_LOG}"
    echo "==========================================" >> "${CONTROL_LOG}"
}

# ==================== 主脚本开始 ====================

# 记录脚本开始时间
SCRIPT_START=$(date +%s)
echo "实验控制脚本开始执行: $(date)"
echo "实验目录: ${EXPERIMENT_DIR}"
echo ""

# 创建日志目录
create_log_directories

# 初始化控制日志
echo "实验控制日志" > "${CONTROL_LOG}"
echo "开始时间: $(date)" >> "${CONTROL_LOG}"
echo "实验目录: ${EXPERIMENT_DIR}" >> "${CONTROL_LOG}"
echo "脚本列表: ${EXPERIMENT_SCRIPTS[*]}" >> "${CONTROL_LOG}"
echo "==========================================" >> "${CONTROL_LOG}"
echo "" >> "${CONTROL_LOG}"

# 检查实验目录是否存在
if [ ! -d "${EXPERIMENT_DIR}" ]; then
    echo "错误: 实验目录 ${EXPERIMENT_DIR} 不存在"
    echo "请确保实验目录存在并包含实验脚本"
    exit 1
fi

# 统计信息
total_scripts=${#EXPERIMENT_SCRIPTS[@]}
successful_scripts=0
failed_scripts=0
failed_experiments=()

echo "找到 ${total_scripts} 个实验脚本:"
for i in "${!EXPERIMENT_SCRIPTS[@]}"; do
    echo "  $((i+1)). ${EXPERIMENT_NAMES[i]} (${EXPERIMENT_SCRIPTS[i]})"
done
echo ""

# 移除了“询问是否继续执行”的交互，直接开始执行所有实验
echo "开始自动执行所有实验..."
echo ""

# 依次执行所有实验
for i in "${!EXPERIMENT_SCRIPTS[@]}"; do
    script_name="${EXPERIMENT_SCRIPTS[i]}"
    exp_name="${EXPERIMENT_NAMES[i]}"
    script_index=$((i+1))
    
    execute_experiment "${script_name}" "${exp_name}" "${script_index}" "${total_scripts}"
    exit_code=$?
    
    if [ ${exit_code} -eq 0 ]; then
        successful_scripts=$((successful_scripts + 1))
    else
        failed_scripts=$((failed_scripts + 1))
        failed_experiments+=("${exp_name} (${script_name})")
    fi
    
    # 移除了“询问是否继续下一个实验”的交互，无论上一个是否失败都继续执行下一个
done

# 记录脚本结束时间
SCRIPT_END=$(date +%s)
SCRIPT_DURATION=$((SCRIPT_END - SCRIPT_START))

# 显示执行摘要
show_summary "${total_scripts}" "${successful_scripts}" "${failed_scripts}" "${SCRIPT_DURATION}"

# 显示失败的实验
if [ ${failed_scripts} -gt 0 ]; then
    echo ""
    echo "失败的实验:"
    for failed_exp in "${failed_experiments[@]}"; do
        echo "  - ${failed_exp}"
    done
    echo ""
    echo "请检查 ${CONTROL_LOG} 和各个实验的日志文件以获取详细信息"
fi

echo ""
echo "所有实验执行完成!"
echo "控制脚本总耗时: ${SCRIPT_DURATION} 秒"

exit 0