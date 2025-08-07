# syntax=docker/dockerfile:1.4

# --- Builder Stage ---
# This stage installs system dependencies and Python packages into a virtual environment.
# It uses the 'devel' image which contains the full CUDA toolkit needed for building packages.
FROM nvidia/cuda:11.3.1-devel-ubuntu20.04 AS builder

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHON_VERSION=3.9
ENV VENV_PATH=/opt/venv

# Install system dependencies in a single layer for efficiency.
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        software-properties-common \
        git \
        ninja-build && \
    add-apt-repository -y ppa:deadsnakes/ppa && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        python${PYTHON_VERSION} \
        python${PYTHON_VERSION}-dev \
        python${PYTHON_VERSION}-venv && \
    rm -rf /var/lib/apt/lists/*

# Create and prepare a virtual environment.
RUN python${PYTHON_VERSION} -m venv ${VENV_PATH}
ENV PATH="${VENV_PATH}/bin:${PATH}"

# Upgrade pip
RUN pip install --no-cache-dir --upgrade pip

# Install Python dependencies from requirements.txt.
# This layer is cached and will only be rebuilt if requirements.txt changes.
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt


# --- Final Stage ---
# This stage creates the final, smaller runtime image.
# It uses the 'runtime' image which is smaller than 'devel'.
FROM nvidia/cuda:11.3.1-runtime-ubuntu20.04

ENV DEBIAN_FRONTEND=noninteractive
ENV VENV_PATH=/opt/venv
ENV PATH="${VENV_PATH}/bin:${PATH}"

# Copy the virtual environment with installed packages from the builder stage.
COPY --from=builder ${VENV_PATH} ${VENV_PATH}

# Install minimal runtime system dependencies (Python and Git).
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        software-properties-common \
        git && \
    add-apt-repository -y ppa:deadsnakes/ppa && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        python3.9 && \
    rm -rf /var/lib/apt/lists/* && \
    ln -s /usr/bin/python3.9 /usr/bin/python

# Set up the application directory and clone the repository.
# Using a shallow clone and removing .git history reduces image size.
WORKDIR /app
RUN git clone --depth 1 https://github.com/tezhang65/optspa.git . && \
    rm -rf .git

# Create a generic output directory. Users should mount a volume here.
RUN mkdir -p /app/output

# Set the entrypoint to the main script.
# The CMD provides default arguments (--help), which can be easily overridden.
ENTRYPOINT ["python", "main.py"]
CMD ["--help"]
