FROM jupyterhub/jupyterhub:latest

# Remove conflicting older Node.js dev packages before installing Node.js 18
RUN apt-get update && \
    apt-get remove -y libnode-dev libnode72 && \
    apt-get install -y \
        curl \
        gnupg \
        libpam0g-dev \
        libnss-sss \
        python3-pip \
        python3-dev \
        environment-modules \
        sudo && \
    curl -fsSL https://deb.nodesource.com/setup_18.x | bash - && \
    apt-get install -y nodejs && \
    npm install -g configurable-http-proxy && \
    pip install notebook jupyterlab

# Create a JupyterHub user
RUN useradd -ms /bin/bash jupyterhub

# Create logging directory
RUN mkdir -p /var/log/jupyterhub-users && chmod 755 /var/log/jupyterhub-users

# Create a script to dynamically create users if they don't exist
RUN echo '#!/bin/bash\n\
USERNAME=$1\n\
USER_ID=$2\n\
GROUP_ID=$3\n\
if ! id "$USERNAME" &>/dev/null; then\n\
    groupadd -g "$GROUP_ID" "$USERNAME" 2>/dev/null || true\n\
    useradd -u "$USER_ID" -g "$GROUP_ID" -s /bin/bash -m "$USERNAME"\n\
    # Allow user to install packages locally\n\
    mkdir -p "/home/users/$USERNAME/.local/bin"\n\
    chown -R "$USERNAME:$GROUP_ID" "/home/users/$USERNAME"\n\
else\n\
    # User exists, ensure proper setup\n\
    mkdir -p "/home/users/$USERNAME/.local/bin" 2>/dev/null || true\n\
fi\n\
# Always ensure user is in sudo group (for both new and existing users)\n\
usermod -aG sudo "$USERNAME" 2>/dev/null || true\n\
# Create user log file with proper permissions\n\
touch "/var/log/jupyterhub-users/$USERNAME.log"\n\
chmod 666 "/var/log/jupyterhub-users/$USERNAME.log"' > /usr/local/bin/create-user.sh && \
chmod +x /usr/local/bin/create-user.sh

# Configure sudo for apt commands without password
RUN echo '%sudo ALL=(ALL) NOPASSWD: /usr/bin/apt, /usr/bin/apt-get, /usr/bin/dpkg' >> /etc/sudoers

# Create simple command logging for bash history
RUN echo '#!/bin/bash\n\
# Simple command logger\n\
USERNAME=$(whoami)\n\
LOGFILE="/var/log/jupyterhub-users/$USERNAME.log"\n\
if [ -n "$1" ]; then\n\
    echo "$(date \"+%Y-%m-%d %H:%M:%S\") - $USERNAME: $*" >> "$LOGFILE" 2>/dev/null\n\
fi' > /usr/local/bin/log-command.sh && \
chmod +x /usr/local/bin/log-command.sh

# Create a bash profile addition for logging
RUN echo '# Command logging setup\n\
log_command() {\n\
    local cmd="$1"\n\
    if [[ -n "$cmd" && "$cmd" != "log_command"* ]]; then\n\
        local timestamp=$(date "+%Y-%m-%d %H:%M:%S")\n\
        local username=$(whoami)\n\
        local logfile="/var/log/jupyterhub-users/$username.log"\n\
        echo "$timestamp - $username: $cmd" >> "$logfile" 2>/dev/null || true\n\
    fi\n\
}\n\
\n\
# Override common commands to log them\n\
apt() {\n\
    log_command "apt $*"\n\
    command apt "$@"\n\
}\n\
\n\
sudo() {\n\
    log_command "sudo $*"\n\
    command sudo "$@"\n\
}\n\
\n\
pip() {\n\
    log_command "pip $*"\n\
    command pip "$@"\n\
}\n\
\n\
# Export functions to make them available in all shells\n\
export -f log_command apt sudo pip' > /etc/profile.d/command-logging.sh && \
chmod +x /etc/profile.d/command-logging.sh

# Set working directory (optional)
WORKDIR /srv/jupyterhub


