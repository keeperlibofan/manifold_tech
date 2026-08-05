FROM osrf/ros:noetic-desktop-full

SHELL ["/bin/bash", "-lc"]

ENV DEBIAN_FRONTEND=noninteractive
ENV ROS_DISTRO=noetic
ENV DISABLE_ROS1_EOL_WARNINGS=1

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    git \
    pkg-config \
    libavcodec-dev \
    libavformat-dev \
    libeigen3-dev \
    libgtk2.0-dev \
    libopencv-dev \
    libssl-dev \
    libswscale-dev \
    libusb-1.0-0-dev \
    libyaml-cpp-dev \
    python3-yaml \
    ros-noetic-cv-bridge \
    ros-noetic-image-transport \
    ros-noetic-message-generation \
    ros-noetic-message-runtime \
    ros-noetic-pcl-ros \
    ros-noetic-rviz \
    ros-noetic-tf \
    ros-noetic-tf2-ros \
    usbutils \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /ws

CMD ["bash"]
