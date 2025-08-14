c = get_config()

c.JupyterHub.bind_url = 'http://:8899'
c.JupyterHub.authenticator_class = 'jupyterhub.auth.PAMAuthenticator'
c.PAMAuthenticator.service = 'login'

# ✅ Add this line here
c.Authenticator.allow_all = True

# Optional: make specific users admin
c.Authenticator.admin_users = {'testad'}

# Set notebook defaults
c.Spawner.default_url = '/lab'
c.Spawner.notebook_dir = '/workspace/{username}'
c.Spawner.environment = {
    'HOME': '/home/users/{username}',
    'PATH': '/home/users/{username}/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin'
}

# Pre-spawn hook to create users dynamically
def create_user_if_not_exists(spawner):
    username = spawner.user.name
    import pwd
    import subprocess
    import os
    try:
        user_info = pwd.getpwnam(username)
        user_id = user_info.pw_uid
        group_id = user_info.pw_gid
    except KeyError:
        # Default fallback values if user lookup fails
        user_id = 1000
        group_id = 1000
    
    # Run the user creation script
    subprocess.run(['/usr/local/bin/create-user.sh', username, str(user_id), str(group_id)], check=True)
    
    # Create workspace directory with symlinks
    workspace_dir = f'/workspace/{username}'
    os.makedirs(workspace_dir, exist_ok=True)
    
    # Create symlinks to user home, projects, and analytics
    links = [
        (f'/home/users/{username}', f'{workspace_dir}/users'),
        ('/home/projects', f'{workspace_dir}/projects'),
        ('/mnt/remote/analytics', f'{workspace_dir}/analytics')
    ]
    
    for target, link_path in links:
        if os.path.exists(target) and not os.path.exists(link_path):
            os.symlink(target, link_path)
    
    # Set ownership
    subprocess.run(['chown', '-R', f'{user_id}:{group_id}', workspace_dir], check=True)
    
    return None

c.Spawner.pre_spawn_hook = create_user_if_not_exists

c.Authenticator.delete_invalid_users = True

