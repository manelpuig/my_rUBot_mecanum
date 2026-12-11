#!/bin/bash

source /opt/ros/humble/setup.bash
source /opt/orbbec_ws/install/local_setup.bash

# The student workspace is optional and must not affect the admin container.
if [[ "$(id -un)" == student ]]; then
    # Completion is useful only in interactive shells.
    if [[ $- == *i* ]]; then
        if [[ -r /usr/share/bash-completion/bash_completion ]]; then
            source /usr/share/bash-completion/bash_completion
        fi
        if [[ -r /usr/share/colcon_argcomplete/hook/colcon-argcomplete.bash ]]; then
            source /usr/share/colcon_argcomplete/hook/colcon-argcomplete.bash
        fi
    fi
    student_workspace=/home/student/my_rUBot_mecanum
    if [[ -r "$student_workspace/install/local_setup.bash" ]]; then
        source "$student_workspace/install/local_setup.bash"
    elif [[ $- == *i* ]]; then
        if [[ ! -d "$student_workspace/src" ]]; then
            echo 'Student workspace not found. Clone your repository with:'
            echo '  git clone YOUR_FORK_URL /home/student/my_rUBot_mecanum'
        else
            echo 'Student workspace is not built. Run:'
            echo '  cd /home/student/my_rUBot_mecanum && colcon build'
            echo '  source install/local_setup.bash'
        fi
    fi
    unset student_workspace
fi
