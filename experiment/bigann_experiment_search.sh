#!/bin/bash

export OMP_NUM_THREADS=1
export OMP_WAIT_POLICY=passive   # 禁止线程忙等

# BIGANN实验脚本

# ==================== 配置区域 ====================
# 请在这里设置参数

# 全局工作目录
GLOBAL_DIR="/mnt/save/bigann"

# 日志和记录目录（基于全局路径）
LOG_DIR="${GLOBAL_DIR}/record"

# 时间监测日志（仅用于build_disk_index和build_memory_index）
TIMING_LOG="${LOG_DIR}/timing.log"

# 索引构造内存开销监测日志
INDEX_MEM_LOG="${LOG_DIR}/index_memory_usage.log"

# 搜索开销监测日志（分别记录topk=1和topk=10，将在运行时创建时间戳子目录）
SEARCH_LOG_BASE_DIR="${LOG_DIR}"

# 采样间隔（秒），用于监控内存和CPU
SAMPLING_INTERVAL=60  # 每分钟采样一次

# topk=1时的Ls参数（多个参数以空格分隔）
TOP1_LS="25 27 29 31 33 35 37 39 41 43 45 50 55 60 70 80 90 100 110 120 130 140 150 175 200 250 300 350 400"

# topk=10时的Ls参数（多个参数以空格分隔）
TOP10_LS="75 80 85 90 100 120 140 180 200 220 240 260 280 300 325 350 375 400 450 500 550 600 700 800 900"

# 其他路径
PIPEANN_DIR="/mnt/PipeANN"
DATA_DIR="/mnt/data/bigann"
INDEX_NAME="bigann_index"

# ==================== 函数定义 ====================

# 创建目录
create_directories() {
    echo "创建日志目录: ${LOG_DIR}"
    mkdir -p "${LOG_DIR}"
    if [ $? -ne 0 ]; then
        echo "错误: 无法创建日志目录 ${LOG_DIR}"
        exit 1
    fi
}

# 记录时间函数（仅用于索引构造命令）
record_timing() {
    local command_name="$1"
    local start_time="$2"
    local end_time="$3"
    local duration="$4"
    
    echo "==========================================" >> "${TIMING_LOG}"
    echo "命令: ${command_name}" >> "${TIMING_LOG}"
    echo "开始时间: ${start_time}" >> "${TIMING_LOG}"
    echo "结束时间: ${end_time}" >> "${TIMING_LOG}"
    echo "耗时: ${duration} 秒" >> "${TIMING_LOG}"
    echo "==========================================" >> "${TIMING_LOG}"
    echo "" >> "${TIMING_LOG}"
}

# 监控索引构造内存使用（只监测内存）
monitor_index_memory() {
    local pid="$1"
    local command_name="$2"
    
    echo "开始监控索引构造进程 PID: ${pid}" >> "${INDEX_MEM_LOG}"
    echo "监控命令: ${command_name}" >> "${INDEX_MEM_LOG}"
    echo "时间,内存使用(kB)" >> "${INDEX_MEM_LOG}"
    
    while kill -0 "${pid}" 2>/dev/null; do
        # 获取内存使用情况
        if [ -f "/proc/${pid}/status" ]; then
            mem_usage=$(grep VmRSS "/proc/${pid}/status" | awk '{print $2}')
            current_time=$(date "+%Y-%m-%d %H:%M:%S")
            echo "${current_time},${mem_usage}" >> "${INDEX_MEM_LOG}"
        fi
        
        sleep ${SAMPLING_INTERVAL}
    done
    
    echo "监控结束: PID ${pid}" >> "${INDEX_MEM_LOG}"
    echo "" >> "${INDEX_MEM_LOG}"
}

# 监控搜索命令（监测内存和CPU）
monitor_search() {
    local pid="$1"
    local topk="$2"
    local log_file="$3"
    
    echo "开始监控搜索进程 PID: ${pid}" >> "${log_file}"
    echo "监控参数: topk=${topk}" >> "${log_file}"
    echo "时间,内存使用(kB),CPU使用率(%)" >> "${log_file}"
    
    while kill -0 "${pid}" 2>/dev/null; do
        current_time=$(date "+%Y-%m-%d %H:%M:%S")
        
        # 获取内存使用情况
        mem_usage="N/A"
        if [ -f "/proc/${pid}/status" ]; then
            mem_usage=$(grep VmRSS "/proc/${pid}/status" | awk '{print $2}')
        fi
        
        # 获取CPU使用率
        cpu_usage=$(ps -p "${pid}" -o %cpu --no-headers 2>/dev/null | tr -d ' ' || echo "0")
        
        echo "${current_time},${mem_usage},${cpu_usage}" >> "${log_file}"
        
        sleep ${SAMPLING_INTERVAL}
    done
    
    echo "监控结束: PID ${pid}" >> "${log_file}"
    echo "" >> "${log_file}"
}

# ==================== 主脚本开始 ====================

# 切换到全局工作目录
echo "切换到全局工作目录: ${GLOBAL_DIR}"
cd "${GLOBAL_DIR}" || {
    echo "错误: 无法切换到目录 ${GLOBAL_DIR}"
    exit 1
}

# 检查必要目录是否存在
echo "检查必要目录..."
if [ ! -d "${PIPEANN_DIR}" ]; then
    echo "错误: ${PIPEANN_DIR} 不存在"
    exit 1
fi

if [ ! -d "${DATA_DIR}" ]; then
    echo "错误: ${DATA_DIR} 不存在"
    exit 1
fi

# 创建日志目录
create_directories

# 清空或创建日志文件
echo "索引构造时间监测日志 - BIGANN实验" > "${TIMING_LOG}"
echo "开始时间: $(date)" >> "${TIMING_LOG}"
echo "==========================================" >> "${TIMING_LOG}"
echo "" >> "${TIMING_LOG}"

echo "索引构造内存使用监控日志 - BIGANN实验" > "${INDEX_MEM_LOG}"
echo "开始时间: $(date)" >> "${INDEX_MEM_LOG}"
echo "" >> "${INDEX_MEM_LOG}"

# 记录脚本开始时间
SCRIPT_START=$(date +%s)
echo "BIGANN实验脚本开始执行: $(date)"
echo ""


# ==================== 步骤: 搜索磁盘索引 ====================
echo ""
echo "步骤: 搜索磁盘索引..."

# 创建时间戳目录用于保存搜索日志
SEARCH_TIMESTAMP=$(date "+%Y-%m-%d_%H-%M-%S")
SEARCH_LOG_DIR="${SEARCH_LOG_BASE_DIR}/search_${SEARCH_TIMESTAMP}"
echo "创建搜索日志目录: ${SEARCH_LOG_DIR}"
mkdir -p "${SEARCH_LOG_DIR}"

# 定义搜索日志文件路径
SEARCH_MEM_CPU_TOP1_LOG="${SEARCH_LOG_DIR}/search_top1_usage.log"
SEARCH_MEM_CPU_TOP10_LOG="${SEARCH_LOG_DIR}/search_top10_usage.log"
SEARCH_OUTPUT_TOP1_LOG="${SEARCH_LOG_DIR}/search_top1_output.log"
SEARCH_OUTPUT_TOP10_LOG="${SEARCH_LOG_DIR}/search_top10_output.log"

# 初始化搜索日志文件
echo "搜索开销监控日志 (topk=1) - BIGANN实验" > "${SEARCH_MEM_CPU_TOP1_LOG}"
echo "开始时间: $(date)" >> "${SEARCH_MEM_CPU_TOP1_LOG}"
echo "日志目录: ${SEARCH_LOG_DIR}" >> "${SEARCH_MEM_CPU_TOP1_LOG}"
echo "" >> "${SEARCH_MEM_CPU_TOP1_LOG}"

echo "搜索开销监控日志 (topk=10) - BIGANN实验" > "${SEARCH_MEM_CPU_TOP10_LOG}"
echo "开始时间: $(date)" >> "${SEARCH_MEM_CPU_TOP10_LOG}"
echo "日志目录: ${SEARCH_LOG_DIR}" >> "${SEARCH_MEM_CPU_TOP10_LOG}"
echo "" >> "${SEARCH_MEM_CPU_TOP10_LOG}"

# 初始化搜索程序输出日志
echo "搜索程序输出日志 (topk=1) - BIGANN实验" > "${SEARCH_OUTPUT_TOP1_LOG}"
echo "开始时间: $(date)" >> "${SEARCH_OUTPUT_TOP1_LOG}"
echo "命令: search_disk_index uint8 ${INDEX_NAME} 8 32 ${DATA_DIR}/bigann_query.bbin ${DATA_DIR}/bigann_groundtruth.bin 1 l2 pq 2 0 ${TOP1_LS}" >> "${SEARCH_OUTPUT_TOP1_LOG}"
echo "==========================================" >> "${SEARCH_OUTPUT_TOP1_LOG}"
echo "" >> "${SEARCH_OUTPUT_TOP1_LOG}"

echo "搜索程序输出日志 (topk=10) - BIGANN实验" > "${SEARCH_OUTPUT_TOP10_LOG}"
echo "开始时间: $(date)" >> "${SEARCH_OUTPUT_TOP10_LOG}"
echo "命令: search_disk_index uint8 ${INDEX_NAME} 8 32 ${DATA_DIR}/bigann_query.bbin ${DATA_DIR}/bigann_groundtruth.bin 10 l2 pq 2 0 ${TOP10_LS}" >> "${SEARCH_OUTPUT_TOP10_LOG}"
echo "==========================================" >> "${SEARCH_OUTPUT_TOP10_LOG}"
echo "" >> "${SEARCH_OUTPUT_TOP10_LOG}"

# 执行topk=1的搜索（一次性传入所有Ls参数）
echo "执行 topk=1 的搜索..."
SEARCH_CMD_TOP1="${PIPEANN_DIR}/build/tests/search_disk_index uint8 ${INDEX_NAME} 8 32 ${DATA_DIR}/bigann_query.bbin ${DATA_DIR}/bigann_groundtruth.bin 1 l2 pq 2 0 ${TOP1_LS}"
echo "执行命令: ${SEARCH_CMD_TOP1}"

# 在后台执行命令并获取PID，同时将程序输出重定向到日志文件
${SEARCH_CMD_TOP1} > >(tee -a "${SEARCH_OUTPUT_TOP1_LOG}") 2>&1 &
SEARCH_PID_TOP1=$!

# 启动监控（内存和CPU）
monitor_search "${SEARCH_PID_TOP1}" "1" "${SEARCH_MEM_CPU_TOP1_LOG}" &
MONITOR_PID_TOP1=$!

# 等待搜索命令完成
wait ${SEARCH_PID_TOP1}
SEARCH_EXIT_CODE_TOP1=$?

# 停止监控
kill ${MONITOR_PID_TOP1} 2>/dev/null

# 记录搜索程序退出码和结束时间到输出日志
echo "" >> "${SEARCH_OUTPUT_TOP1_LOG}"
echo "==========================================" >> "${SEARCH_OUTPUT_TOP1_LOG}"
echo "搜索程序结束时间: $(date)" >> "${SEARCH_OUTPUT_TOP1_LOG}"
echo "退出码: ${SEARCH_EXIT_CODE_TOP1}" >> "${SEARCH_OUTPUT_TOP1_LOG}"

if [ ${SEARCH_EXIT_CODE_TOP1} -eq 0 ]; then
    echo "topk=1 搜索完成"
else
    echo "警告: topk=1 搜索退出码: ${SEARCH_EXIT_CODE_TOP1}"
fi

echo ""

# 执行topk=10的搜索（一次性传入所有Ls参数）
echo "执行 topk=10 的搜索..."
SEARCH_CMD_TOP10="${PIPEANN_DIR}/build/tests/search_disk_index uint8 ${INDEX_NAME} 8 32 ${DATA_DIR}/bigann_query.bbin ${DATA_DIR}/bigann_groundtruth.bin 10 l2 pq 0 0 ${TOP10_LS}"
echo "执行命令: ${SEARCH_CMD_TOP10}"

# 在后台执行命令并获取PID，同时将程序输出重定向到日志文件
${SEARCH_CMD_TOP10} > >(tee -a "${SEARCH_OUTPUT_TOP10_LOG}") 2>&1 &
SEARCH_PID_TOP10=$!

# 启动监控（内存和CPU）
monitor_search "${SEARCH_PID_TOP10}" "10" "${SEARCH_MEM_CPU_TOP10_LOG}" &
MONITOR_PID_TOP10=$!

# 等待搜索命令完成
wait ${SEARCH_PID_TOP10}
SEARCH_EXIT_CODE_TOP10=$?

# 停止监控
kill ${MONITOR_PID_TOP10} 2>/dev/null

# 记录搜索程序退出码和结束时间到输出日志
echo "" >> "${SEARCH_OUTPUT_TOP10_LOG}"
echo "==========================================" >> "${SEARCH_OUTPUT_TOP10_LOG}"
echo "搜索程序结束时间: $(date)" >> "${SEARCH_OUTPUT_TOP10_LOG}"
echo "退出码: ${SEARCH_EXIT_CODE_TOP10}" >> "${SEARCH_OUTPUT_TOP10_LOG}"

if [ ${SEARCH_EXIT_CODE_TOP10} -eq 0 ]; then
    echo "topk=10 搜索完成"
else
    echo "警告: topk=10 搜索退出码: ${SEARCH_EXIT_CODE_TOP10}"
fi

# ==================== 脚本结束 ====================
SCRIPT_END=$(date +%s)
SCRIPT_DURATION=$((SCRIPT_END - SCRIPT_START))

echo ""
echo "=========================================="
echo "BIGANN实验脚本执行完成!"
echo "总耗时: ${SCRIPT_DURATION} 秒"
echo ""
echo "日志文件位置:"
echo "  - 时间监测日志: ${TIMING_LOG}"
echo "  - 索引构造内存开销: ${INDEX_MEM_LOG}"
echo "  - 搜索开销目录: ${SEARCH_LOG_DIR}"
echo "    - search_top1_usage.log (内存/CPU监控)"
echo "    - search_top1_output.log (程序输出)"
echo "    - search_top10_usage.log (内存/CPU监控)"
echo "    - search_top10_output.log (程序输出)"
echo "=========================================="

# 将总执行时间添加到时间记录文件
echo "" >> "${TIMING_LOG}"
echo "==========================================" >> "${TIMING_LOG}"
echo "脚本总执行时间" >> "${TIMING_LOG}"
echo "开始时间: $(date -d @${SCRIPT_START} '+%Y-%m-%d %H:%M:%S')" >> "${TIMING_LOG}"
echo "结束时间: $(date -d @${SCRIPT_END} '+%Y-%m-%d %H:%M:%S')" >> "${TIMING_LOG}"
echo "总耗时: ${SCRIPT_DURATION} 秒" >> "${TIMING_LOG}"
echo "==========================================" >> "${TIMING_LOG}"

echo "正在执行ECS实例停止操作..."
python3 /mnt/stop_ecs_instance.py

exit 0