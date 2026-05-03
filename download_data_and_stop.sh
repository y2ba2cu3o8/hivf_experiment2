#!/bin/bash
# 数据集下载脚本（下载完成后自动停止ECS实例）
# 特性：后台运行、完整日志、错误处理、下载完成后停机
# 执行方式：nohup sh /mnt/download_data_and_stop.sh > /mnt/download_stop.log 2>&1 &

# ===================== 核心配置区 =====================
# 数据存储根目录（挂载的2T磁盘/mnt下，避免系统盘满）
DATA_DIR="/mnt/data"
# 日志文件（整合下载+停机日志）
LOG_FILE="/mnt/download_and_stop.log"
# 停机脚本路径
STOP_ECS_SCRIPT="/mnt/stop_ecs_instance.py"
# 要停止的ECS实例ID
INSTANCE_ID="i-j6cgji3f6y6kzy2c2580"
# 下载工具配置（断点续传、静默模式）
WGET_OPTS="-c --no-check-certificate -q"

# ===================== 日志函数（带时间戳） =====================
log() {
    timestamp=$(date +"%Y-%m-%d_%H.%M.%S")
    local log_msg="[$timestamp] $1"
    echo "${log_msg}" >> "${LOG_FILE}"
    echo "${log_msg}"
}

# ===================== 错误处理函数 =====================
handle_error() {
    log "❌ $1 失败！错误码：$?"
    log "脚本异常终止，将尝试停止ECS实例..."
    # 即使下载失败，也执行停机（按需：若仅下载成功才停机，可注释这行）
    execute_stop_ecs
    exit 1
}

# ===================== 停机执行函数 =====================
execute_stop_ecs() {
    log "开始执行ECS实例停机操作..."
    if [ -f "${STOP_ECS_SCRIPT}" ]; then
        python3 "${STOP_ECS_SCRIPT}" "${INSTANCE_ID}"
        if [ $? -eq 0 ]; then
            log "✅ ECS实例${INSTANCE_ID}停机成功！"
        else
            log "❌ ECS实例${INSTANCE_ID}停机失败！"
        fi
    else
        log "❌ 停机脚本不存在：${STOP_ECS_SCRIPT}"
    fi
}

# ===================== 主下载逻辑 =====================
main() {
    # 1. 初始化日志（清空旧日志或创建新日志）
    > "${LOG_FILE}"
    log "===== 开始执行数据集下载脚本 ====="
    log "数据存储目录：${DATA_DIR}"
    log "日志文件：${LOG_FILE}"

    # 2. 创建主数据目录
    log "创建主数据目录：${DATA_DIR}"
    mkdir -p "${DATA_DIR}" || handle_error "创建主数据目录"

    # 3. 下载并处理 bigann 数据集
    log "===== 开始下载 bigann 数据集 ====="
    BIGANN_DIR="${DATA_DIR}/bigann"
    mkdir -p "${BIGANN_DIR}" || handle_error "创建bigann目录"

    # 下载base文件并解压
    log "下载 bigann_base.bvecs.gz"
    wget ${WGET_OPTS} "ftp://ftp.irisa.fr/local/texmex/corpus/bigann_base.bvecs.gz" -P "${BIGANN_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "下载bigann_base.bvecs.gz"
    log "解压 bigann_base.bvecs.gz"
    gunzip "${BIGANN_DIR}/bigann_base.bvecs.gz" >> "${LOG_FILE}" 2>&1 || handle_error "解压bigann_base.bvecs.gz"

    # 下载query文件并解压
    log "下载 bigann_query.bvecs.gz"
    wget ${WGET_OPTS} "ftp://ftp.irisa.fr/local/texmex/corpus/bigann_query.bvecs.gz" -P "${BIGANN_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "下载bigann_query.bvecs.gz"
    log "解压 bigann_query.bvecs.gz"
    gunzip "${BIGANN_DIR}/bigann_query.bvecs.gz" >> "${LOG_FILE}" 2>&1 || handle_error "解压bigann_query.bvecs.gz"

    # 下载gt文件并解压
    log "下载 bigann_gnd.tar.gz"
    wget ${WGET_OPTS} "ftp://ftp.irisa.fr/local/texmex/corpus/bigann_gnd.tar.gz" -P "${BIGANN_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "下载bigann_gnd.tar.gz"
    log "解压 bigann_gnd.tar.gz"
    tar xzf "${BIGANN_DIR}/bigann_gnd.tar.gz" -C "${BIGANN_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "解压bigann_gnd.tar.gz"

    # 4. 下载并处理 sift 数据集
    log "===== 开始下载 sift 数据集 ====="
    SIFT_DIR="${DATA_DIR}/sift"
    mkdir -p "${SIFT_DIR}" || handle_error "创建sift目录"

    log "下载 sift.tar.gz"
    wget ${WGET_OPTS} "ftp://ftp.irisa.fr/local/texmex/corpus/sift.tar.gz" -P "${SIFT_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "下载sift.tar.gz"
    log "解压 sift.tar.gz"
    tar xzf "${SIFT_DIR}/sift.tar.gz" -C "${SIFT_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "解压sift.tar.gz"

    # 5. 下载并处理 gist 数据集
    log "===== 开始下载 gist 数据集 ====="
    GIST_DIR="${DATA_DIR}/gist"
    mkdir -p "${GIST_DIR}" || handle_error "创建gist目录"

    log "下载 gist.tar.gz"
    wget ${WGET_OPTS} "ftp://ftp.irisa.fr/local/texmex/corpus/gist.tar.gz" -P "${GIST_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "下载gist.tar.gz"
    log "解压 gist.tar.gz"
    tar xzf "${GIST_DIR}/gist.tar.gz" -C "${GIST_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "解压gist.tar.gz"

    # 6. 下载并处理 deep 数据集
    log "===== 开始下载 deep 数据集 ====="
    DEEP_DIR="${DATA_DIR}/deep"
    mkdir -p "${DEEP_DIR}" || handle_error "创建deep目录"

    log "下载 deep base.1B.fbin"
    wget ${WGET_OPTS} "https://storage.yandexcloud.net/yandex-research/ann-datasets/DEEP/base.1B.fbin" -P "${DEEP_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "下载deep base.1B.fbin"

    log "下载 deep query.public.10K.fbin"
    wget ${WGET_OPTS} "https://storage.yandexcloud.net/yandex-research/ann-datasets/DEEP/query.public.10K.fbin" -P "${DEEP_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "下载deep query.public.10K.fbin"

    log "下载 deep deep_new_groundtruth.public.10K.bin"
    wget ${WGET_OPTS} "https://storage.yandexcloud.net/yandex-research/ann-datasets/deep_new_groundtruth.public.10K.bin" -P "${DEEP_DIR}/" >> "${LOG_FILE}" 2>&1 || handle_error "下载deep_new_groundtruth.public.10K.bin"

    # 7. 所有数据集下载完成
    log "===== 所有数据集下载&解压完成 ====="
    log "数据存储路径：${DATA_DIR}"

    # 8. 执行停机操作（核心需求）
    execute_stop_ecs

    # 9. 脚本正常结束
    log "===== 脚本执行完毕 ====="
    exit 0
}

# ===================== 启动主逻辑 =====================
main
